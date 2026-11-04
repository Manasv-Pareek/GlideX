import SwiftUI
import UserNotifications

/// Notifications tab: shows current authorization status and lets the user
/// request permission or open System Settings if access was denied.
struct NotificationSettingsView: View {

    @State private var authStatus: UNAuthorizationStatus = .notDetermined

    var body: some View {
        Form {
            Section {
                statusContent
            } header: {
                Text("Task Reminders")
            } footer: {
                Text("Glide schedules a notification for each task that has a due date.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 200)
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            authStatus = settings.authorizationStatus
        }
    }

    // MARK: - Status Content

    @ViewBuilder
    private var statusContent: some View {
        switch authStatus {

        case .authorized, .provisional, .ephemeral:
            Label("Notifications are enabled", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            Text("Glide will alert you when tasks are due, with options to complete or snooze.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Remove All Pending Reminders") {
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            }
            .foregroundStyle(.red)

        case .denied:
            Label("Notifications are blocked", systemImage: "bell.slash.fill")
                .foregroundStyle(.orange)
            Text("To receive task reminders, allow notifications for Glide in System Settings.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Open Notification Settings") {
                NSWorkspace.shared.open(
                    URL(string: "x-apple.systempreferences:com.apple.preference.notifications")!
                )
            }
            .buttonStyle(.borderedProminent)

        default:
            Text("Glide can send you a notification when each task is due.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Enable Notifications") {
                Task {
                    await NotificationManager.shared.requestPermission()
                    let settings = await UNUserNotificationCenter.current().notificationSettings()
                    authStatus = settings.authorizationStatus
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

#Preview {
    NotificationSettingsView()
}
