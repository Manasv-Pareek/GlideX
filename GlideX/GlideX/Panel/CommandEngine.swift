import SwiftUI
import SwiftData

// MARK: - CommandPreview

/// Read-only summary shown in the bar before the user commits a command.
struct CommandPreview {
    let summary: String         // e.g. "Mark 4 tasks done"
    let detail: String          // e.g. "Project: Work"
    let icon: String            // SF Symbol
    let color: Color
    let affectedCount: Int
    let canExecute: Bool        // false for unknownCommand or 0-task no-ops
}

// MARK: - CommandActionResult

/// Feedback shown briefly in the bar after a command executes.
struct CommandActionResult {
    let message: String
    let icon: String
    let color: Color
}

// MARK: - PanelFilterBox

/// NSObject wrapper so `CommandFilter` (a non-ObjC type) can travel
/// through `NotificationCenter.userInfo`.
final class PanelFilterBox: NSObject {
    let filter: CommandFilter
    init(_ filter: CommandFilter) { self.filter = filter }
}

// MARK: - CommandEngine

struct CommandEngine {

    // MARK: - Preview (pure, no mutation)

    static func preview(
        _ command: ParsedCommand,
        tasks: [GlideTask]
    ) -> CommandPreview {
        switch command {

        case .addTask:
            // Shouldn't reach here; handled separately
            return CommandPreview(
                summary: "", detail: "", icon: "plus",
                color: .accentColor, affectedCount: 0, canExecute: false
            )

        case .markDone(let filter):
            let targets = incomplete(matching: tasks, filter: filter)
            return CommandPreview(
                summary:       "Mark \(pluralise(targets.count, "task")) done",
                detail:        CommandParser.extractFilter(from: []) == nil
                                   ? scopeLabel(filter)
                                   : scopeLabel(filter),
                icon:          "checkmark.circle.fill",
                color:         .green,
                affectedCount: targets.count,
                canExecute:    targets.count > 0
            )

        case .reschedule(let filter, let date):
            let targets = incomplete(matching: tasks, filter: filter)
            return CommandPreview(
                summary:       "Move \(pluralise(targets.count, "task")) to \(relativeDate(date))",
                detail:        scopeLabel(filter),
                icon:          "calendar.badge.clock",
                color:         .blue,
                affectedCount: targets.count,
                canExecute:    targets.count > 0
            )

        case .setPriority(let filter, let priority):
            let targets = incomplete(matching: tasks, filter: filter)
            return CommandPreview(
                summary:       "Set \(pluralise(targets.count, "task")) to \(priority.label.lowercased()) priority",
                detail:        scopeLabel(filter),
                icon:          priority.sfSymbol,
                color:         Color(hex: priority.color) ?? .orange,
                affectedCount: targets.count,
                canExecute:    targets.count > 0
            )

        case .clearCompleted:
            let completed = tasks.filter { $0.isCompleted }
            return CommandPreview(
                summary:       "Remove \(pluralise(completed.count, "completed task"))",
                detail:        "Permanently deleted",
                icon:          "trash",
                color:         .red,
                affectedCount: completed.count,
                canExecute:    completed.count > 0
            )

        case .show(let filter):
            let count = matching(tasks: tasks, filter: filter).count
            return CommandPreview(
                summary:       "Show \(pluralise(count, "task"))",
                detail:        scopeLabel(filter),
                icon:          "line.3.horizontal.decrease.circle",
                color:         .purple,
                affectedCount: count,
                canExecute:    true     // show with 0 is still valid (clears filter)
            )

        case .unknownCommand(let hint):
            return CommandPreview(
                summary:       "Unknown command",
                detail:        hint,
                icon:          "questionmark.circle",
                color:         .secondary,
                affectedCount: 0,
                canExecute:    false
            )
        }
    }

    // MARK: - Execute (mutates context)

    static func execute(
        _ command: ParsedCommand,
        tasks: [GlideTask],
        context: ModelContext
    ) -> CommandActionResult {
        switch command {

        case .addTask:
            return CommandActionResult(message: "", icon: "plus", color: .accentColor)

        case .markDone(let filter):
            let targets = incomplete(matching: tasks, filter: filter)
            targets.forEach { $0.complete() }
            try? context.save()
            return CommandActionResult(
                message: "\(targets.count) task\(targets.count == 1 ? "" : "s") marked done",
                icon:    "checkmark.circle.fill",
                color:   .green
            )

        case .reschedule(let filter, let date):
            let targets = incomplete(matching: tasks, filter: filter)
            targets.forEach {
                $0.dueDate    = date
                $0.modifiedAt = .now
            }
            try? context.save()
            return CommandActionResult(
                message: "\(targets.count) task\(targets.count == 1 ? "" : "s") moved to \(relativeDate(date))",
                icon:    "calendar.badge.clock",
                color:   .blue
            )

        case .setPriority(let filter, let priority):
            let targets = incomplete(matching: tasks, filter: filter)
            targets.forEach { $0.priority = priority }
            try? context.save()
            return CommandActionResult(
                message: "\(targets.count) task\(targets.count == 1 ? "" : "s") set to \(priority.label.lowercased())",
                icon:    priority.sfSymbol,
                color:   Color(hex: priority.color) ?? .orange
            )

        case .clearCompleted:
            let targets = tasks.filter { $0.isCompleted }
            targets.forEach { context.delete($0) }
            try? context.save()
            return CommandActionResult(
                message: "\(targets.count) completed task\(targets.count == 1 ? "" : "s") removed",
                icon:    "trash",
                color:   .red
            )

        case .show(let filter):
            NotificationCenter.default.post(
                name:     .glideFilterPanel,
                object:   nil,
                userInfo: ["filter": PanelFilterBox(filter)]
            )
            let count = matching(tasks: tasks, filter: filter).count
            return CommandActionResult(
                message: "Showing \(count) task\(count == 1 ? "" : "s")",
                icon:    "line.3.horizontal.decrease.circle",
                color:   .purple
            )

        case .unknownCommand:
            return CommandActionResult(
                message: "Couldn't understand that command",
                icon:    "questionmark.circle",
                color:   .secondary
            )
        }
    }

    // MARK: - Filter Matching

    /// Returns all tasks matching `filter`, regardless of completion state.
    static func matching(tasks: [GlideTask], filter: CommandFilter) -> [GlideTask] {
        switch filter {
        case .all:
            return tasks
        case .project(let name):
            return tasks.filter {
                $0.project?.name.localizedCaseInsensitiveCompare(name) == .orderedSame
            }
        case .tag(let name):
            return tasks.filter {
                $0.tags.contains { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
            }
        case .priority(let p):
            return tasks.filter { $0.priority == p }
        case .smartList(let kind):
            switch kind {
            case .today:
                return tasks.filter { $0.isDueToday && !$0.isCompleted }
            case .overdue:
                return tasks.filter { $0.isOverdue }
            case .unplanned:
                return tasks.filter { $0.dueDate == nil && !$0.isCompleted }
            case .scheduled:
                let tomorrow = Calendar.current.date(
                    byAdding: .day, value: 1,
                    to: Calendar.current.startOfDay(for: .now)
                )!
                return tasks.filter {
                    guard let due = $0.dueDate else { return false }
                    return due >= tomorrow && !$0.isCompleted
                }
            case .pinned:
                return tasks.filter { $0.isPinned && !$0.isCompleted }
            }
        }
    }

    // MARK: - Helpers

    /// Incomplete tasks matching `filter` — the set that mutation commands act on.
    private static func incomplete(matching tasks: [GlideTask], filter: CommandFilter) -> [GlideTask] {
        matching(tasks: tasks, filter: filter).filter { !$0.isCompleted }
    }

    private static func pluralise(_ count: Int, _ noun: String) -> String {
        "\(count) \(noun)\(count == 1 ? "" : "s")"
    }

    static func scopeLabel(_ filter: CommandFilter) -> String {
        switch filter {
        case .all:              return "All incomplete tasks"
        case .project(let n):   return "Project: \(n)"
        case .tag(let n):       return "Tag: @\(n)"
        case .priority(let p):  return "\(p.label) priority"
        case .smartList(let k): return k.label.prefix(1).uppercased() + k.label.dropFirst()
        }
    }

    static func relativeDate(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date)    { return "today" }
        if Calendar.current.isDateInTomorrow(date) { return "tomorrow" }
        let f = DateFormatter(); f.dateFormat = "EEE, MMM d"
        return f.string(from: date)
    }
}
