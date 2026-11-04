import AppIntents
import SwiftData
import OSLog

// MARK: - Add Task Intent

/// Siri / Shortcuts intent that creates a new task in Glide.
///
/// Usage examples:
///   "Add Buy milk to Glide"
///   "Add Finish report to my Glide tasks"
///   "Remind me to Call dentist in Glide"
struct AddTaskIntent: AppIntent {

    static var title:       LocalizedStringResource = "Add Task to Glide"
    static var description: IntentDescription       = IntentDescription(
        "Creates a new task in Glide.",
        categoryName: "Create"
    )

    // MARK: - Parameters

    // Named "taskTitle" (not "title") to avoid shadowing AppIntent.title metadata.
    @Parameter(title: "Title", description: "The task title.")
    var taskTitle: String

    @Parameter(title: "Due Date", description: "Optional deadline for the task.")
    var dueDate: Date?

    @Parameter(title: "Priority", description: "Task urgency level.")
    var priority: PriorityAppEnum?

    // MARK: - Perform

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let taskTitle    = taskTitle
        let taskDueDate  = dueDate
        let taskPriority = priority?.glideValue ?? Priority.none

        await MainActor.run {
            let context = ModelContext(ModelContainer.glide)
            let task    = GlideTask(
                title:    taskTitle,
                dueDate:  taskDueDate,
                priority: taskPriority
            )
            context.insert(task)
            try? context.save()
            NotificationManager.shared.scheduleReminder(for: task)
            SpotlightIndexer.shared.reindex(task)
        }

        return .result(dialog: "Added '\(taskTitle)' to Glide.")
    }
}

// MARK: - Priority App Enum

/// Bridges Glide's `Priority` type to AppIntents-compatible enum.
enum PriorityAppEnum: String, AppEnum {
    case none
    case low
    case medium
    case high

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Priority"

    static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .none:   "None",
        .low:    "Low",
        .medium: "Medium",
        .high:   "High"
    ]

    var glideValue: Priority {
        switch self {
        case .none:   return .none
        case .low:    return .low
        case .medium: return .medium
        case .high:   return .high
        }
    }
}

// MARK: - App Shortcuts Provider

/// Registers Siri voice phrases that trigger Glide's intents.
/// Phrases appear in the Shortcuts app under Glide's category.
struct GlideShortcuts: AppShortcutsProvider {

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                // String parameters cannot be embedded in Siri phrase templates
                // (only AppEntity / AppEnum types are allowed). Siri will ask
                // for the task title interactively when these phrases are triggered.
                "Add a task in \(.applicationName)",
                "Create a task in \(.applicationName)",
                "Add to my \(.applicationName) list"
            ],
            shortTitle: "Add Task",
            systemImageName: "checkmark.circle"
        )
    }
}
