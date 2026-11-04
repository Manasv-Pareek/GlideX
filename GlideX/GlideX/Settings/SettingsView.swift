import SwiftUI

/// Root view for the native Settings window (⌘,).
///
/// Three tabs rendered as icon toolbar items — the macOS 14 native
/// settings style is applied automatically by the `Settings` scene.
struct SettingsView: View {

    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem { Label("General", systemImage: "gearshape") }

            GestureSettingsView()
                .tabItem { Label("Gesture", systemImage: "hand.draw") }

            ShortcutsSettingsView()
                .tabItem { Label("Shortcuts", systemImage: "keyboard") }

            NotificationSettingsView()
                .tabItem { Label("Notifications", systemImage: "bell.badge") }

            AccountsSettingsView()
                .tabItem { Label("Accounts", systemImage: "person.badge.key") }

            CustomCommandsSettingsView()
                .tabItem { Label("Commands", systemImage: "wand.and.sparkles") }
        }
        .frame(width: 480)
    }
}

#Preview {
    SettingsView()
}
