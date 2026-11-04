import UserNotifications
import AppKit
import OSLog

/// Manages local deadline notifications for Glide tasks.
///
/// - Requests `UNUserNotificationCenter` permission on first launch.
/// - Schedules a calendar-triggered notification for each task with a future `dueDate`.
/// - Registers two action buttons: "Mark Complete" (authentication required) and "Snooze 1 Hour".
/// - Conforms to `UNUserNotificationCenterDelegate` to show banners even when the app is active.
@MainActor
final class NotificationManager: NSObject {

    // MARK: - Singleton

    static let shared = NotificationManager()
    private let log = Logger(subsystem: "com.glide.app", category: "Notifications")
    private override init() { super.init() }

    // MARK: - Permission

    func requestPermission() async {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            if granted {
                registerCategories()
                log.info("Notification permission granted")
            } else {
                log.warning("Notification permission denied")
            }
        } catch {
            log.error("Notification permission request failed: \(error)")
        }
    }

    // MARK: - Categories

    private func registerCategories() {
        let completeAction = UNNotificationAction(
            identifier: Action.complete.rawValue,
            title: "Mark Complete",
            options: .authenticationRequired
        )
        let snoozeAction = UNNotificationAction(
            identifier: Action.snooze.rawValue,
            title: "Snooze 1 Hour"
        )
        let category = UNNotificationCategory(
            identifier: Category.taskDue.rawValue,
            actions: [completeAction, snoozeAction],
            intentIdentifiers: [],
            options: .customDismissAction
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    // MARK: - Schedule / Cancel

    /// Schedules (or cancels) a reminder for `task` based on its current `dueDate`.
    func scheduleReminder(for task: GlideTask) {
        guard
            let dueDate = task.dueDate,
            dueDate > .now,
            !task.isCompleted
        else {
            cancelReminder(for: task)
            return
        }

        let content                = UNMutableNotificationContent()
        content.title              = task.title.isEmpty ? "Task Due" : task.title
        content.body               = "Tap to view or complete this task in Glide."
        content.sound              = .default
        content.categoryIdentifier = Category.taskDue.rawValue
        content.userInfo           = ["notificationID": task.notificationID]

        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: dueDate
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let request = UNNotificationRequest(
            identifier: task.notificationID,
            content: content,
            trigger: trigger
        )

        UNUserNotificationCenter.current().add(request) { [weak self] error in
            if let error { self?.log.error("Schedule failed: \(error)") }
        }
        log.debug("Scheduled reminder for '\(task.title)' at \(dueDate)")
    }

    /// Removes a pending notification for this task.
    func cancelReminder(for task: GlideTask) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [task.notificationID])
    }

    /// Clears all pending Glide notifications, then reschedules for every outstanding task.
    /// Call on app launch to sync after tasks may have changed while app was closed.
    func rescheduleAll(tasks: [GlideTask]) {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        for task in tasks where !task.isCompleted {
            scheduleReminder(for: task)
        }
        log.info("Rescheduled reminders for \(tasks.count) tasks")
    }

    // MARK: - Constants

    enum Category: String {
        case taskDue = "GLIDE_TASK_DUE"
    }

    enum Action: String {
        case complete = "GLIDE_COMPLETE"
        case snooze   = "GLIDE_SNOOZE"
    }
}

// MARK: - UNUserNotificationCenterDelegate

extension NotificationManager: UNUserNotificationCenterDelegate {

    /// Show banner + play sound even when Glide is the frontmost app.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    /// Handle action button taps and default (banner tap) response.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo  = response.notification.request.content.userInfo
        let notifID   = userInfo["notificationID"] as? String ?? ""

        switch response.actionIdentifier {

        case Action.complete.rawValue:
            // Use Notification.Name() directly to avoid referencing the static
            // property from a nonisolated context (bypasses any @MainActor inference).
            NotificationCenter.default.post(
                name: Notification.Name("glide.markTaskComplete"),
                object: nil,
                userInfo: ["notificationID": notifID]
            )

        case Action.snooze.rawValue:
            // Re-schedule the same notification 1 hour from now
            let content = response.notification.request.content.mutableCopy()
                as! UNMutableNotificationContent
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3_600, repeats: false)
            let request = UNNotificationRequest(
                identifier: response.notification.request.identifier + ".snooze",
                content: content,
                trigger: trigger
            )
            center.add(request, withCompletionHandler: nil)
            log.info("Task snoozed 1 hour: \(notifID)")

        case UNNotificationDefaultActionIdentifier:
            // Banner was tapped — bring Glide to front
            DispatchQueue.main.async {
                NSApp.activate(ignoringOtherApps: true)
                NotificationCenter.default.post(
                    name: Notification.Name("glide.openMainWindow"),
                    object: nil
                )
            }

        default:
            break
        }

        completionHandler()
    }
}
