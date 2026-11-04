import SwiftData
import Foundation

// MARK: - GlideTask

/// Core task entity. Named `GlideTask` (not `Task`) to avoid collision with
/// Swift Concurrency's `Task` type.
///
/// CloudKit compatibility rules observed throughout:
/// - Every stored property has a default value.
/// - Enum types are stored as their `Int` raw values.
/// - Relationships are optional or have `.cascade` delete rules.
/// - No `@Attribute(.unique)` constraints (CloudKit doesn't support them).
@Model
final class GlideTask {

    // MARK: - Core

    var title: String         = ""
    var notes: String         = ""
    var location: String      = ""
    var dueDate: Date?        = nil   // start date/time
    var endTime: Date?        = nil   // end time for time-bounded tasks (nil = all-day / no range)
    var createdAt: Date       = Date.now
    var modifiedAt: Date      = Date.now

    // MARK: - Status

    var isCompleted: Bool     = false
    var completedAt: Date?    = nil
    var isPinned: Bool        = false

    // MARK: - System Integrations

    /// Stable identifier used for UNNotificationRequest and CoreSpotlight items.
    /// Stored (not computed) so it survives app restarts.
    var notificationID: String = UUID().uuidString

    // MARK: - Priority (stored as raw Int for CloudKit + #Predicate compatibility)

    /// Raw backing value — use the `priority` computed property for typed access.
    var priorityRawValue: Int = Priority.none.rawValue

    // MARK: - Source

    /// Raw value backing `sourceType`. Default = manual (0).
    var sourceTypeRawValue: Int = TaskSourceType.manual.rawValue

    /// Gmail thread ID this task was imported from. `nil` = not from Gmail.
    /// Used to deep-link back to the thread and to deduplicate the inbox section.
    var gmailThreadId: String? = nil

    // MARK: - Ordering

    /// Fractional index for drag-and-drop reordering. Use `LexoRank` or
    /// a simple double-spacing scheme (e.g. 1000, 2000, 3000 …).
    var sortOrder: Double     = 0

    // MARK: - Relationships

    /// The project this task belongs to. `nil` = Inbox.
    var project: Project?     = nil

    /// Tags (many-to-many). Inverse declared on `Tag.tasks`.
    @Relationship
    var tags: [Tag]           = []

    /// Child tasks. Deleting a parent cascades to all subtasks.
    @Relationship(deleteRule: .cascade, inverse: \GlideTask.parent)
    var subtasks: [GlideTask] = []

    /// Parent task for subtask hierarchy. `nil` = top-level task.
    var parent: GlideTask?    = nil

    /// Recurrence configuration. Deleting the task removes the rule too.
    @Relationship(deleteRule: .cascade)
    var recurrenceRule: RecurrenceRule? = nil

    // MARK: - Init

    init(
        title: String,
        notes: String      = "",
        location: String   = "",
        dueDate: Date?     = nil,
        endTime: Date?     = nil,
        priority: Priority = .none,
        project: Project?  = nil,
        sortOrder: Double  = 0
    ) {
        self.title            = title
        self.notes            = notes
        self.location         = location
        self.dueDate          = dueDate
        self.endTime          = endTime
        self.priorityRawValue = priority.rawValue
        self.project          = project
        self.sortOrder        = sortOrder
    }

    // MARK: - Computed (not persisted by SwiftData)

    var priority: Priority {
        get { Priority(rawValue: priorityRawValue) ?? .none }
        set {
            priorityRawValue = newValue.rawValue
            modifiedAt = .now
        }
    }

    var sourceType: TaskSourceType {
        get { TaskSourceType(rawValue: sourceTypeRawValue) ?? .manual }
        set { sourceTypeRawValue = newValue.rawValue }
    }

    /// `true` when this task was imported from a Gmail thread.
    var isFromGmail: Bool { gmailThreadId != nil }

    /// True when dueDate is before the start of today and the task isn't done.
    var isOverdue: Bool {
        guard !isCompleted, let due = dueDate else { return false }
        return due < Calendar.current.startOfDay(for: .now)
    }

    /// True when dueDate falls on today (any time).
    var isDueToday: Bool {
        guard let due = dueDate else { return false }
        return Calendar.current.isDateInToday(due)
    }

    /// Graduated overdue urgency used to drive visual escalation across all surfaces.
    /// - `.none`  — not overdue or completed
    /// - `.aging` — 1–2 days late (orange accent)
    /// - `.stale` — 3+ days late (red + inline actions)
    var overdueLevel: OverdueLevel {
        guard !isCompleted, let due = dueDate else { return .none }
        let cal  = Calendar.current
        let days = cal.dateComponents(
            [.day],
            from: cal.startOfDay(for: due),
            to:   cal.startOfDay(for: .now)
        ).day ?? 0
        switch days {
        case ..<1:  return .none
        case 1...2: return .aging
        default:    return .stale
        }
    }

    /// Whole days this task is overdue. Returns 0 if not overdue.
    var daysOverdue: Int {
        guard let due = dueDate else { return 0 }
        let cal = Calendar.current
        return max(0, cal.dateComponents(
            [.day],
            from: cal.startOfDay(for: due),
            to:   cal.startOfDay(for: .now)
        ).day ?? 0)
    }

    /// Marks the task complete and stamps `completedAt`.
    func complete() {
        isCompleted = true
        completedAt = .now
        modifiedAt  = .now
    }

    /// Reverses completion.
    func reopen() {
        isCompleted = false
        completedAt = nil
        modifiedAt  = .now
    }
}

// MARK: - Priority

/// Task urgency level. Raw `Int` values are stored directly in SwiftData/CloudKit
/// and used in `#Predicate` expressions.
enum Priority: Int, Codable, CaseIterable, Identifiable {
    case none   = 0
    case low    = 1
    case medium = 2
    case high   = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none:   return "None"
        case .low:    return "Low"
        case .medium: return "Medium"
        case .high:   return "High"
        }
    }

    var sfSymbol: String {
        switch self {
        case .none:   return "circle"
        case .low:    return "arrow.down.circle.fill"
        case .medium: return "equal.circle.fill"
        case .high:   return "exclamationmark.circle.fill"
        }
    }

    var color: String {   // hex, consumed by Color(hex:)
        switch self {
        case .none:   return "8E8E93"   // systemGray
        case .low:    return "34C759"   // systemGreen
        case .medium: return "FF9500"   // systemOrange
        case .high:   return "FF3B30"   // systemRed
        }
    }
}

// MARK: - TaskSourceType

/// Where the task originated. Stored as raw `Int` for CloudKit compatibility.
enum TaskSourceType: Int, Codable {
    case manual   = 0   // created directly in Glide
    case gmail    = 1   // imported from a Gmail thread
    case calendar = 2   // created from a calendar event (future)
}

// MARK: - OverdueLevel

/// Visual urgency tier for overdue tasks. Computed from `daysOverdue`.
/// Drives accent colours and inline action availability on all surfaces.
enum OverdueLevel {
    case none    // not overdue or completed
    case aging   // 1–2 days overdue → orange accent
    case stale   // 3+ days overdue  → red accent + inline Reschedule / Delete
}
