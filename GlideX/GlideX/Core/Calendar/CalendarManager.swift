import AppKit
import Combine
import EventKit
import OSLog

private extension EKAuthorizationStatus {
    var debugDescription: String {
        switch self {
        case .notDetermined: return "notDetermined"
        case .restricted:    return "restricted"
        case .denied:        return "denied"
        case .fullAccess:    return "fullAccess"
        case .writeOnly:     return "writeOnly"
        @unknown default:    return "unknown(\(rawValue))"
        }
    }
}

/// Async wrapper around EventKit.
///
/// Publishes `upcomingEvents` — a 30-day window of non-all-day events —
/// so every consumer (panel, main window) stays in sync automatically.
/// The store observer re-fetches whenever the user edits Calendar.app externally.
@MainActor
final class CalendarManager: ObservableObject {

    // MARK: - Singleton

    static let shared = CalendarManager()
    private let store = EKEventStore()
    private let log   = Logger(subsystem: "com.glide.app", category: "CalendarManager")

    // MARK: - Published

    @Published private(set) var authStatus: EKAuthorizationStatus =
        EKEventStore.authorizationStatus(for: .event)

    /// All non-all-day events from today through 30 days ahead, sorted by start date.
    /// Consumers filter this to their own date range; no separate fetch needed.
    @Published private(set) var upcomingEvents: [EKEvent] = []

    // MARK: - Init

    private init() {
        // Re-fetch whenever Calendar.app changes (edits, deletions, new events)
        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: store,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in await self.refresh() }
        }
    }

    // MARK: - Computed

    var isGranted: Bool { authStatus == .fullAccess }

    // MARK: - Reminders Auth

    @Published private(set) var remindersAuthStatus: EKAuthorizationStatus =
        EKEventStore.authorizationStatus(for: .reminder)

    var isRemindersGranted: Bool { remindersAuthStatus == .fullAccess }

    func requestRemindersAccessIfNeeded() async {
        let current = EKEventStore.authorizationStatus(for: .reminder)
        log.info("Reminders auth status: \(current.debugDescription)")
        guard current == .notDetermined else {
            remindersAuthStatus = current
            return
        }
        do {
            let granted = try await store.requestFullAccessToReminders()
            remindersAuthStatus = granted ? .fullAccess : .denied
            log.info("Reminders access: \(granted ? "granted" : "denied")")
        } catch {
            log.error("Reminders access request failed: \(error.localizedDescription)")
            remindersAuthStatus = .denied
        }
    }

    // MARK: - Create Calendar Event

    /// Creates an EKEvent for the task.
    /// - Explicit `endTime`: timed event from `dueDate` → `endTime`.
    /// - `dueDate` with non-midnight time only: 1-hour timed event.
    /// - Otherwise: all-day event on the due date (or today).
    func createEvent(title: String, notes: String, location: String,
                     dueDate: Date?, endTime: Date?) throws {
        guard isGranted else {
            log.warning("createEvent called without calendar access")
            return
        }
        let event = EKEvent(eventStore: store)
        event.title    = title
        event.location = location.isEmpty ? nil : location
        event.notes    = notes.isEmpty ? nil : notes

        let cal    = Calendar.current
        let target = dueDate ?? .now

        if let end = endTime {
            // Explicit start → end range
            event.startDate = target
            event.endDate   = end
            event.isAllDay  = false
        } else {
            let comps   = cal.dateComponents([.hour, .minute], from: target)
            let hasTime = (comps.hour ?? 0) != 0 || (comps.minute ?? 0) != 0
            if hasTime {
                event.startDate = target
                event.endDate   = cal.date(byAdding: .hour, value: 1, to: target)!
                event.isAllDay  = false
            } else {
                event.startDate = cal.startOfDay(for: target)
                event.endDate   = cal.date(byAdding: .day, value: 1, to: event.startDate)!
                event.isAllDay  = true
            }
        }
        event.calendar = store.defaultCalendarForNewEvents

        try store.save(event, span: .thisEvent)
        log.info("Created calendar event: \"\(title)\" \(event.startDate) → \(event.endDate)")
        Task { await refresh() }
    }

    // MARK: - Create Reminder

    /// Creates an EKReminder in Reminders.app.
    func createReminder(title: String, notes: String, dueDate: Date?) throws {
        guard isRemindersGranted else {
            log.warning("createReminder called without reminders access")
            return
        }
        let reminder       = EKReminder(eventStore: store)
        reminder.title     = title
        reminder.notes     = notes.isEmpty ? nil : notes
        if let d = dueDate {
            reminder.dueDateComponents = Calendar.current
                .dateComponents([.year, .month, .day], from: d)
        }
        reminder.calendar = store.defaultCalendarForNewReminders()
        try store.save(reminder, commit: true)
        log.info("Created reminder: \"\(title)\"")
    }

    // MARK: - Dismiss (mark calendar event as done)

    private let dismissedKey = "glide.dismissedCalendarEvents"

    /// Event identifiers the user has marked complete. Persisted in UserDefaults.
    private var dismissedEventIDs: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: dismissedKey) ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: dismissedKey) }
    }

    /// Marks an event as done — removes it from the published list immediately.
    func dismiss(_ eventID: String) {
        guard !eventID.isEmpty else { return }
        var ids = dismissedEventIDs
        ids.insert(eventID)
        dismissedEventIDs = ids
        upcomingEvents.removeAll { $0.eventIdentifier == eventID }
        log.info("Calendar event dismissed: \(eventID)")
    }

    /// Restores a previously dismissed event (used if user wants to undo).
    func undismiss(_ eventID: String) {
        var ids = dismissedEventIDs
        ids.remove(eventID)
        dismissedEventIDs = ids
        Task { await refresh() }
    }

    // MARK: - Permission

    /// Requests full calendar access if not yet determined, then fetches events.
    /// Safe to call repeatedly — no-ops when access is already resolved.
    func requestAccessIfNeeded() async {
        let current = EKEventStore.authorizationStatus(for: .event)
        log.info("Calendar auth status: \(current.debugDescription)")
        guard current == .notDetermined else {
            authStatus = current
            if current == .fullAccess { await refresh() }
            return
        }
        do {
            log.info("Requesting full calendar access…")
            let granted = try await store.requestFullAccessToEvents()
            authStatus  = granted ? .fullAccess : .denied
            if granted { await refresh() }
            log.info("Calendar access result: \(granted ? "granted" : "denied")")
        } catch {
            log.error("Calendar access request failed: \(error.localizedDescription)")
            authStatus = .denied
        }
    }

    /// Forces a new permission request regardless of current status.
    /// Used by Settings "Re-request Access" button after a TCC reset.
    func forceRequestAccess() async {
        do {
            log.info("Force-requesting calendar access…")
            let granted = try await store.requestFullAccessToEvents()
            authStatus  = granted ? .fullAccess : .denied
            if granted { await refresh() }
            log.info("Force-request result: \(granted ? "granted" : "denied")")
        } catch {
            log.error("Force-request failed: \(error.localizedDescription)")
        }
    }

    /// Opens macOS Privacy & Security settings for Calendar.
    /// Use when access is denied and the user needs to re-grant manually.
    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Refresh

    /// Fetches the 30-day event window and publishes it.
    /// Called automatically on grant and on `EKEventStoreChanged`.
    func refresh() async {
        guard isGranted else { return }
        let cal   = Calendar.current
        let start = cal.startOfDay(for: .now)
        guard let end = cal.date(byAdding: .day, value: 30, to: start) else { return }
        upcomingEvents = fetchSync(from: start, to: end)
        log.debug("Calendar refreshed — \(self.upcomingEvents.count) events loaded")
    }

    // MARK: - Filtered Accessors

    /// Events whose start date falls on `date`.
    func events(on date: Date) -> [EKEvent] {
        let cal = Calendar.current
        return upcomingEvents.filter { cal.isDate($0.startDate, inSameDayAs: date) }
    }

    /// Events starting tomorrow or later (for the Scheduled section).
    func futureEvents() -> [EKEvent] {
        let cal      = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: .now))!
        return upcomingEvents.filter { $0.startDate >= tomorrow }
    }

    // MARK: - Private

    private func fetchSync(from start: Date, to end: Date) -> [EKEvent] {
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let dismissed = dismissedEventIDs
        return store.events(matching: predicate)
            .filter { !$0.isAllDay && !dismissed.contains($0.eventIdentifier ?? "") }
            .sorted { $0.startDate < $1.startDate }
    }
}
