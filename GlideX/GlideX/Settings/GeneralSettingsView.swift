import SwiftUI
import ServiceManagement
import AppKit
import EventKit

// MARK: - Appearance Mode

/// App-level appearance override, persisted in UserDefaults.
/// `apply()` must be called on the main thread.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "system"
    case light  = "light"
    case dark   = "dark"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "System"
        case .light:  return "Light"
        case .dark:   return "Dark"
        }
    }

    /// Applies the appearance to `NSApp` immediately.
    func apply() {
        switch self {
        case .system: NSApp.appearance = nil
        case .light:  NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:   NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    /// Reads the saved mode from UserDefaults, defaulting to `.system`.
    static func current() -> AppearanceMode {
        let raw = UserDefaults.standard.string(forKey: "glide.appearance") ?? "system"
        return AppearanceMode(rawValue: raw) ?? .system
    }
}

// MARK: - General Settings View

/// General tab: Launch at Login + Appearance + Calendar integration.
struct GeneralSettingsView: View {

    @State private var launchAtLogin: Bool         = false
    @State private var appearance: AppearanceMode  = AppearanceMode.current()
    @ObservedObject private var calendar           = CalendarManager.shared

    var body: some View {
        Form {
            // ── Launch at Login ─────────────────────────────────────────
            Section {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        applyLaunchAtLogin(enabled)
                    }

                Text("Glide starts automatically when you log in and stays in your menu bar.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            // ── Appearance ──────────────────────────────────────────────
            Section {
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppearanceMode.allCases) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: appearance) { _, newMode in
                    UserDefaults.standard.set(newMode.rawValue, forKey: "glide.appearance")
                    newMode.apply()
                }
            }

            // ── Calendar Integration ────────────────────────────────────
            Section {
                HStack {
                    Label("Calendar", systemImage: "calendar")
                        .font(.body)

                    Spacer()

                    calendarStatusBadge
                }

                switch calendar.authStatus {
                case .notDetermined:
                    Text("Grant Glide access to Calendar so your events appear alongside tasks in Today and Scheduled.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Connect Calendar…") {
                        Task { await CalendarManager.shared.requestAccessIfNeeded() }
                    }
                    .buttonStyle(.borderedProminent)

                case .fullAccess:
                    Text("Your calendar events appear in Today and Scheduled alongside your tasks. Events update automatically when you change them in Calendar.app.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("Refresh Now") {
                        Task { await CalendarManager.shared.refresh() }
                    }
                    .buttonStyle(.bordered)

                case .denied, .restricted:
                    Text("Calendar access was denied. Open Privacy & Security settings to re-enable it, then relaunch Glide.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Button("Open Privacy Settings…") {
                            CalendarManager.shared.openPrivacySettings()
                        }
                        .buttonStyle(.bordered)
                        Button("Re-request Access") {
                            Task { await CalendarManager.shared.forceRequestAccess() }
                        }
                        .buttonStyle(.borderedProminent)
                    }

                default:
                    EmptyView()
                }
            } header: {
                Text("Calendar Integration")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 380)
        .onAppear {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            appearance    = AppearanceMode.current()
        }
    }

    @ViewBuilder
    private var calendarStatusBadge: some View {
        switch calendar.authStatus {
        case .fullAccess:
            Label("Connected", systemImage: "checkmark.circle.fill")
                .font(.caption.bold())
                .foregroundStyle(.green)
        case .denied, .restricted:
            Label("Denied", systemImage: "xmark.circle.fill")
                .font(.caption.bold())
                .foregroundStyle(.red)
        default:
            Label("Not connected", systemImage: "circle.dashed")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Launch at Login

    private func applyLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Revert toggle to reflect actual state (e.g. unsigned build)
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

#Preview {
    GeneralSettingsView()
}
