import Foundation
import EventKit
import SwiftData
import OSLog

/// Drives the time-aware menu-bar badge independently of the swipe panel.
///
/// Fires on a 5-minute rolling timer. Each tick re-evaluates `TimeSlot.current`
/// and fetches the task counts relevant to that window of the day, then posts
/// `.glideTaskCountChanged` so `AppDelegate.updateBadge` remains the single
/// source of truth for rendering the badge icon and menu summary.
///
/// **Time windows:**
/// - Morning   (09:00–10:00) — full today count; set the day's agenda
/// - Midday    (10:00–16:00) — overdue + high-priority only; reduce noise
/// - Afternoon (16:00–18:00) — remaining today tasks; wrap-up nudge
/// - Evening   (18:00–09:00) — carried-over or tomorrow preview; wind down
@MainActor
final class BadgeScheduler {

    // MARK: - Singleton

    static let shared = BadgeScheduler()
    private init() {}

    private let log = Logger(subsystem: "com.glide.app", category: "BadgeScheduler")

    // MARK: - Timer

    private var timer: Timer?

    /// Start the scheduler. Call once from `applicationDidFinishLaunching`
    /// after the menu bar item has been set up.
    func start() {
        log.info("BadgeScheduler started — slot: \(TimeSlot.current.rawValue)")
        tick()            // fire immediately so badge is correct on launch
        scheduleTimer()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        log.info("BadgeScheduler stopped")
    }

    /// Schedule a repeating 5-minute timer on the common run-loop mode so it
    /// fires even while a menu is tracking (important for a menu-bar app).
    private func scheduleTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 5 * 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: - Tick

    private func tick() {
        let slot    = TimeSlot.current
        let context = ModelContext(ModelContainer.glide)

        // ── Counts ──────────────────────────────────────────────────────────

        let overdue = fetchCount(SmartList.overdue.fetchDescriptor(), in: context)
        let today   = fetchCount(SmartList.today.fetchDescriptor(),   in: context)

        // High-priority incomplete tasks (any due date)
        let highVal     = Priority.high.rawValue
        let highPriDesc = FetchDescriptor<GlideTask>(
            predicate: #Predicate<GlideTask> { task in
                !task.isCompleted && task.priorityRawValue == highVal
            }
        )
        let highPri = fetchCount(highPriDesc, in: context)

        // Tomorrow's tasks (for evening wind-down message)
        let cal        = Calendar.current
        let todayStart = cal.startOfDay(for: .now)
        let tmrStart   = cal.date(byAdding: .day, value: 1, to: todayStart)!
        let tmrEnd     = cal.date(byAdding: .day, value: 1, to: tmrStart)!
        let dp         = Date.distantPast
        let df         = Date.distantFuture
        let tomorrowDesc = FetchDescriptor<GlideTask>(
            predicate: #Predicate<GlideTask> { task in
                !task.isCompleted &&
                (task.dueDate ?? dp) >= tmrStart &&
                (task.dueDate ?? df) <  tmrEnd
            }
        )
        let tomorrow = fetchCount(tomorrowDesc, in: context)

        // Today's task objects (needed for calendar keyword matching)
        var taskDesc = SmartList.today.fetchDescriptor()
        taskDesc.fetchLimit = 100
        let todayTasks = (try? context.fetch(taskDesc)) ?? []

        // ── Build slot-aware payload ─────────────────────────────────────────

        let slotMessage: String
        switch slot {
        case .morning:
            slotMessage = morningMessage(today: today, overdue: overdue)
        case .midday:
            slotMessage = middayMessage(overdue: overdue, highPri: highPri)
        case .afternoon:
            slotMessage = afternoonMessage(today: today, overdue: overdue)
        case .evening:
            slotMessage = eveningMessage(overdue: overdue, tomorrow: tomorrow)
        }

        // ── Calendar context (overrides slot message when a meeting is near) ──

        let calTrigger = CalendarContextEngine.shared.evaluate(
            events: CalendarManager.shared.upcomingEvents,
            tasks: todayTasks
        )

        var userInfo: [String: Any] = [
            "today":       today,
            "overdue":     overdue,
            "slot":        slot.rawValue,
            "slotMessage": slotMessage,
        ]

        switch calTrigger {
        case .none:
            break   // keep slot message, no triggerLevel key
        case .upcoming(let event, let min, let count):
            userInfo["slotMessage"]  = upcomingMeetingMessage(event: event, minutesAway: min, relatedCount: count)
            userInfo["triggerLevel"] = "upcoming"
        case .imminent(let event, let min, let count):
            userInfo["slotMessage"]  = imminentMeetingMessage(event: event, minutesAway: min, relatedCount: count)
            userInfo["triggerLevel"] = "imminent"
        }

        NotificationCenter.default.post(
            name: .glideTaskCountChanged,
            object: nil,
            userInfo: userInfo
        )
        log.debug("Tick — slot:\(slot.rawValue) today:\(today) overdue:\(overdue) highPri:\(highPri)")
    }

    // MARK: - Fetch Helper

    private func fetchCount(
        _ descriptor: FetchDescriptor<GlideTask>,
        in context: ModelContext
    ) -> Int {
        (try? context.fetchCount(descriptor)) ?? 0
    }

    // MARK: - Message Builders

    private func morningMessage(today: Int, overdue: Int) -> String {
        switch (today, overdue) {
        case (0, 0): return "Nothing scheduled — enjoy your morning"
        case (_, 0): return "\(today) task\(today == 1 ? "" : "s") scheduled for today"
        case (0, _): return "\(overdue) overdue task\(overdue == 1 ? "" : "s") to catch up on"
        default:     return "\(today) today · \(overdue) overdue"
        }
    }

    private func middayMessage(overdue: Int, highPri: Int) -> String {
        switch (overdue, highPri) {
        case (0, 0): return "On track — nothing urgent right now"
        case (_, 0): return "\(overdue) overdue task\(overdue == 1 ? "" : "s")"
        case (0, _): return "\(highPri) high-priority task\(highPri == 1 ? "" : "s")"
        default:     return "\(overdue) overdue · \(highPri) high priority"
        }
    }

    private func afternoonMessage(today: Int, overdue: Int) -> String {
        let remaining = today + overdue
        switch remaining {
        case 0:  return "All clear — great work today"
        case 1:  return "1 task left to wrap up"
        default: return "\(remaining) tasks left to finish today"
        }
    }

    private func eveningMessage(overdue: Int, tomorrow: Int) -> String {
        if overdue > 0 {
            return "\(overdue) task\(overdue == 1 ? "" : "s") carried over to tomorrow"
        } else if tomorrow > 0 {
            return "\(tomorrow) task\(tomorrow == 1 ? "" : "s") coming up tomorrow"
        } else {
            return "You're all set — nothing pending"
        }
    }

    // MARK: - Meeting Message Builders

    private func upcomingMeetingMessage(event: EKEvent, minutesAway: Int, relatedCount: Int) -> String {
        let title = truncated(event.title ?? "Meeting", to: 24)
        let time  = minutesAway == 1 ? "in 1 min" : "in \(minutesAway) min"
        return relatedCount > 0
            ? "\(title) \(time) · \(relatedCount) related task\(relatedCount == 1 ? "" : "s")"
            : "\(title) \(time)"
    }

    private func imminentMeetingMessage(event: EKEvent, minutesAway: Int, relatedCount: Int) -> String {
        let title = truncated(event.title ?? "Meeting", to: 24)
        let time  = minutesAway == 0 ? "starting now" : "in \(minutesAway) min"
        return relatedCount > 0
            ? "\(title) \(time) · \(relatedCount) task\(relatedCount == 1 ? "" : "s")"
            : "\(title) \(time)"
    }

    /// Truncates a string to `max` chars, appending "…" when cut.
    private func truncated(_ string: String, to max: Int) -> String {
        guard string.count > max else { return string }
        return String(string.prefix(max - 1)) + "…"
    }
}

// MARK: - TimeSlot

extension BadgeScheduler {

    /// The current window of the working day, evaluated against the system clock.
    enum TimeSlot: String {
        case morning   = "morning"    // 09:00–10:00
        case midday    = "midday"     // 10:00–16:00
        case afternoon = "afternoon"  // 16:00–18:00
        case evening   = "evening"    // 18:00–09:00 (off-hours)

        static var current: TimeSlot {
            let hour = Calendar.current.component(.hour, from: .now)
            switch hour {
            case 9..<10:  return .morning
            case 10..<16: return .midday
            case 16..<18: return .afternoon
            default:      return .evening
            }
        }
    }
}
