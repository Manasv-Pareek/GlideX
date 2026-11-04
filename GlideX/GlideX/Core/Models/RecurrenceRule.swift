import SwiftData
import Foundation

// MARK: - RecurrenceRule

/// Defines how a completed task automatically creates its next occurrence.
///
/// Phase 6 (detail pane) writes this object; Phase 7 (notifications) reads it
/// to schedule the next `UNUserNotificationCenter` alert.
@Model
final class RecurrenceRule {

    // MARK: - Properties

    /// Raw backing value for `frequency`. Stored as `Int` for CloudKit compat.
    var frequencyRawValue: Int = Frequency.weekly.rawValue

    /// Repeat every N units of the frequency (e.g. every 2 weeks = interval 2, frequency .weekly).
    var interval: Int              = 1

    /// Optional hard stop date. `nil` = repeat indefinitely.
    var endDate: Date?             = nil

    /// ISO weekday numbers (1 = Sunday … 7 = Saturday) for weekly rules that
    /// should fire on specific days. Empty array = repeat on same weekday as original.
    var daysOfWeek: [Int]          = []

    // MARK: - Init

    init(
        frequency: Frequency = .weekly,
        interval: Int        = 1,
        endDate: Date?       = nil,
        daysOfWeek: [Int]    = []
    ) {
        self.frequencyRawValue = frequency.rawValue
        self.interval          = interval
        self.endDate           = endDate
        self.daysOfWeek        = daysOfWeek
    }

    // MARK: - Computed

    var frequency: Frequency {
        get { Frequency(rawValue: frequencyRawValue) ?? .weekly }
        set { frequencyRawValue = newValue.rawValue }
    }

    /// Human-readable summary, e.g. "Every week", "Every 2 months".
    var displayString: String {
        let unit = frequency.unitLabel(plural: interval > 1)
        return interval == 1 ? "Every \(unit)" : "Every \(interval) \(unit)"
    }

    /// Returns the next occurrence date after `from`, or `nil` if the rule
    /// has ended or the calculation fails.
    func nextDate(after from: Date) -> Date? {
        var components = DateComponents()
        switch frequency {
        case .daily:   components.day         = interval
        case .weekly:  components.weekOfYear  = interval
        case .monthly: components.month       = interval
        case .yearly:  components.year        = interval
        }
        guard let next = Calendar.current.date(byAdding: components, to: from) else {
            return nil
        }
        if let end = endDate, next > end { return nil }
        return next
    }
}

// MARK: - Frequency

/// Recurrence period. Raw `Int` values are persisted directly.
enum Frequency: Int, Codable, CaseIterable, Identifiable {
    case daily   = 0
    case weekly  = 1
    case monthly = 2
    case yearly  = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .daily:   return "Daily"
        case .weekly:  return "Weekly"
        case .monthly: return "Monthly"
        case .yearly:  return "Yearly"
        }
    }

    /// Singular or plural unit name for display strings.
    func unitLabel(plural: Bool) -> String {
        switch self {
        case .daily:   return plural ? "days"   : "day"
        case .weekly:  return plural ? "weeks"  : "week"
        case .monthly: return plural ? "months" : "month"
        case .yearly:  return plural ? "years"  : "year"
        }
    }
}
