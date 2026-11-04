import SwiftData
import SwiftUI
import Foundation

// MARK: - Project

/// A named container of tasks. Tasks with `project == nil` live in the Inbox.
@Model
final class Project {

    // MARK: - Properties

    var name: String          = "New Project"
    /// 6-digit hex colour string (e.g. "007AFF"). Use `color` for a SwiftUI `Color`.
    var colorHex: String      = "007AFF"
    /// SF Symbol name for the project icon.
    var iconName: String      = "folder.fill"
    var createdAt: Date       = Date.now
    var sortOrder: Double     = 0
    var isArchived: Bool      = false

    // MARK: - Relationships

    /// All tasks belonging to this project. Deleting the project nullifies
    /// tasks' `project` reference (`.nullify` is the CloudKit-safe default).
    @Relationship(deleteRule: .nullify, inverse: \GlideTask.project)
    var tasks: [GlideTask]    = []

    // MARK: - Init

    init(
        name: String,
        colorHex: String = "007AFF",
        iconName: String = "folder.fill",
        sortOrder: Double = 0
    ) {
        self.name      = name
        self.colorHex  = colorHex
        self.iconName  = iconName
        self.sortOrder = sortOrder
    }

    // MARK: - Computed

    var color: Color { Color(hex: colorHex) ?? .blue }

    /// Non-archived, non-completed tasks.
    var activeTasks: [GlideTask] {
        tasks.filter { !$0.isCompleted }
    }

    var completedTasks: [GlideTask] {
        tasks.filter(\.isCompleted)
    }

    /// 0.0 – 1.0 completion ratio. Returns 0 when there are no tasks.
    var progress: Double {
        guard !tasks.isEmpty else { return 0 }
        return Double(completedTasks.count) / Double(tasks.count)
    }
}
