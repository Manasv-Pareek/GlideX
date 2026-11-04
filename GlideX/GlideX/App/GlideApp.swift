import SwiftUI
import SwiftData

@main
struct GlideApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    // Phase 9: Sparkle auto-updater (starts background checks on launch)
    @StateObject private var updater = SparkleUpdater.shared

    // macOS 14+ approved way to open the Settings scene from non-SwiftUI code
    @Environment(\.openSettings) private var openSettings

    var body: some Scene {
        // Main three-column window
        WindowGroup("Glide", id: "main") {
            ContentView()
                .onReceive(NotificationCenter.default.publisher(for: .glideOpenSettings)) { _ in
                    openSettings()
                }
        }
        .defaultSize(width: 1100, height: 700)
        .modelContainer(ModelContainer.glide)
        .commands {
            // ⌘K — Command bar
            CommandGroup(after: .newItem) {
                Button("Command Bar…") {
                    NotificationCenter.default.post(name: .glideShowCommandBar, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)
            }

            // Phase 9: Check for Updates in the app menu
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    updater.checkForUpdates()
                }
                .disabled(!updater.canCheckForUpdates)
            }

            // Remove default items that don't apply to a task manager
            CommandGroup(replacing: .help) { }
        }

        // Phase 8: real settings UI — model container needed for custom commands
        Settings {
            SettingsView()
        }
        .modelContainer(ModelContainer.glide)
    }
}
