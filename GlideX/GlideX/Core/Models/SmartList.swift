import SwiftData
import SwiftUI

// MARK: - SmartList

/// Built-in filtered views that don't map to a single `Project`.
/// Each case vends a fresh `Predicate<GlideTask>` evaluated at call-time
/// so date comparisons are always relative to *now*.
enum SmartList: String, CaseIterable, Identifiable {
    case today        = "Today"
    case overdue      = "Overdue"
    case unplanned    = "Unplanned"   // tasks with no due date
    case highPriority = "High Priority"
    case completed    = "Completed"

    var id: String { rawValue }

    // MARK: - Appearance

    var sfSymbol: String {
        switch self {
        case .today:        return "sun.max.fill"
        case .overdue:      return "exclamationmark.triangle.fill"
        case .unplanned:    return "circle.dashed"
        case .highPriority: return "flag.fill"
        case .completed:    return "checkmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .today:        return .blue
        case .overdue:      return .red
        case .unplanned:    return .gray
        case .highPriority: return .orange
        case .completed:    return .green
        }
    }

    // MARK: - Predicates

    /// Builds a `Predicate<GlideTask>` scoped to this list.
    ///
    /// **Optional-date safety:** `#Predicate` does not support force-unwrap (`!`).
    /// We use nil-coalescing with sentinel dates so that tasks with `dueDate == nil`
    /// always fall *outside* the desired range:
    /// - Lower-bound checks: `(dueDate ?? .distantPast)` — nil sorts to the past → excluded by `>=` ✓
    /// - Upper-bound checks: `(dueDate ?? .distantFuture)` — nil sorts to the future → excluded by `<` ✓
    /// - Overdue/Today explicitly require `dueDate != nil` to prevent undated tasks leaking in.
    func predicate() -> Predicate<GlideTask> {
        switch self {

        case .today:
            let cal   = Calendar.current
            let start = cal.startOfDay(for: .now)
            let end   = cal.date(byAdding: .day, value: 1, to: start)!
            let dp    = Date.distantPast
            let df    = Date.distantFuture
            return #Predicate<GlideTask> { task in
                !task.isCompleted &&
                task.dueDate != nil &&
                (task.dueDate ?? dp) >= start &&
                (task.dueDate ?? df) <  end
            }

        case .overdue:
            // IMPORTANT: must check dueDate != nil first.
            // Without it, `(nil ?? distantPast) < startOfToday` is true, so
            // every undated task incorrectly matches this predicate.
            let startOfToday = Calendar.current.startOfDay(for: .now)
            let dp           = Date.distantPast
            return #Predicate<GlideTask> { task in
                !task.isCompleted &&
                task.dueDate != nil &&
                (task.dueDate ?? dp) < startOfToday
            }

        case .unplanned:
            return #Predicate<GlideTask> { task in
                !task.isCompleted &&
                task.dueDate == nil
            }

        case .highPriority:
            let highValue = Priority.high.rawValue
            return #Predicate<GlideTask> { task in
                !task.isCompleted &&
                task.priorityRawValue == highValue
            }

        case .completed:
            return #Predicate<GlideTask> { task in
                task.isCompleted
            }
        }
    }

    // MARK: - FetchDescriptor

    /// A ready-to-use `FetchDescriptor` sorted by due date ascending.
    /// Pass directly to `@Query` or `modelContext.fetch(_:)`.
    func fetchDescriptor() -> FetchDescriptor<GlideTask> {
        if self == .completed {
            return FetchDescriptor<GlideTask>(
                predicate: predicate(),
                sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
            )
        }
        return FetchDescriptor<GlideTask>(
            predicate: predicate(),
            sortBy: [
                SortDescriptor(\.dueDate,    order: .forward),
                SortDescriptor(\.createdAt,  order: .forward)
            ]
        )
    }

    // MARK: - Task Count Helper

    /// Returns the number of matching tasks in the given context.
    /// Useful for sidebar badge counts.
    func count(in context: ModelContext) -> Int {
        (try? context.fetchCount(fetchDescriptor())) ?? 0
    }
}
