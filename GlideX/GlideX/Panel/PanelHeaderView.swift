import SwiftUI
import SwiftData

/// Top section of the swipe panel: time-of-day greeting, today's date,
/// task completion summary, and a progress ring.
///
/// Progress is computed as:
///   tasks completed today / (tasks completed today + tasks due today still incomplete)
struct PanelHeaderView: View {

    // All incomplete tasks (for "due today" count)
    @Query(filter: #Predicate<GlideTask> { !$0.isCompleted })
    private var incompleteTasks: [GlideTask]

    // All completed tasks (filtered in-memory for "completed today" count)
    @Query(filter: #Predicate<GlideTask> { $0.isCompleted })
    private var completedTasks: [GlideTask]

    // MARK: - Derived

    private var completedToday: Int {
        completedTasks.filter {
            guard let at = $0.completedAt else { return false }
            return Calendar.current.isDateInToday(at)
        }.count
    }

    private var dueToday: Int {
        incompleteTasks.filter(\.isDueToday).count
    }

    private var progress: Double {
        let total = completedToday + dueToday
        return total > 0 ? Double(completedToday) / Double(total) : 0
    }

    // MARK: - Body

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(greeting)
                    .font(.title3.bold())

                Text(todayString)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                summaryLine
                    .padding(.top, 2)
            }

            Spacer()

            ProgressRing(progress: progress, size: 52)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    // MARK: - Subviews

    @ViewBuilder
    private var summaryLine: some View {
        let total = completedToday + dueToday
        if total == 0 {
            Text("No tasks due today")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        } else if completedToday == total {
            Label("All done!", systemImage: "checkmark.circle.fill")
                .font(.caption2.bold())
                .foregroundStyle(.green)
        } else {
            Text("\(completedToday) of \(total) done")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
    }

    // MARK: - Helpers

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<12:  return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<21: return "Good evening"
        default:      return "Good night"
        }
    }

    private var todayString: String {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d"
        return f.string(from: .now)
    }
}
