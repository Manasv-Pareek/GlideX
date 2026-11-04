import AppKit
import ApplicationServices
import UserNotifications
import SwiftData
import OSLog

private let log = Logger(subsystem: "com.glide.app", category: "AppDelegate")

final class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - Properties

    private var statusItem: NSStatusItem?
    private var summaryItem: NSMenuItem?
    private var taskCountObserver:   (any NSObjectProtocol)?
    private var windowKeyObserver:   (any NSObjectProtocol)?
    private var windowResignObserver: (any NSObjectProtocol)?
    private var windowCloseObserver:  (any NSObjectProtocol)?

    // MARK: - Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Belt-and-suspenders alongside LSUIElement = YES in Info.plist.
        NSApp.setActivationPolicy(.accessory)

        setupMenuBarItem()
        setupWindowActivation()
        setupNotifications()
        BadgeScheduler.shared.start()   // time-aware badge — fires every 5 min
        applyStoredSettings()           // Phase 8: restore appearance + sensitivity
        checkOnboardingOrPermission()   // Phase 8: first-launch gate
        indexSpotlightOnLaunch()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Never quit when windows close — live permanently in the menu bar.
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        BadgeScheduler.shared.stop()
        [taskCountObserver, windowKeyObserver, windowResignObserver, windowCloseObserver]
            .compactMap { $0 }
            .forEach { NotificationCenter.default.removeObserver($0) }
    }

    // MARK: - Window Activation

    /// Toggles the activation policy so GlideX's menu bar appears when its main
    /// window is key, and disappears (Dock icon hidden) when no regular windows are open.
    ///
    /// `.accessory` apps don't show their menu bar even when activated — you must
    /// switch to `.regular` first. We switch back to `.accessory` when the last
    /// non-panel window loses focus or closes, keeping the Dock icon hidden the
    /// rest of the time.
    private func setupWindowActivation() {
        // Main window becomes key → show menu bar
        windowKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let window = notification.object as? NSWindow,
                  !(window is NSPanel) else { return }
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
        }

        // Main window resigns key → hide menu bar if no other regular windows remain
        windowResignObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: nil,
            queue: .main
        ) { _ in
            let hasVisibleRegularWindow = NSApp.windows.contains {
                !($0 is NSPanel) && $0.isVisible && $0.canBecomeKey
            }
            if !hasVisibleRegularWindow {
                NSApp.setActivationPolicy(.accessory)
            }
        }

        // Main window closes → same check as resign
        windowCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { notification in
            guard let closing = notification.object as? NSWindow,
                  !(closing is NSPanel) else { return }
            // Defer so the window is removed from NSApp.windows before we check
            DispatchQueue.main.async {
                let hasVisibleRegularWindow = NSApp.windows.contains {
                    !($0 is NSPanel) && $0.isVisible && $0.canBecomeKey
                }
                if !hasVisibleRegularWindow {
                    NSApp.setActivationPolicy(.accessory)
                }
            }
        }
    }

    // MARK: - Menu Bar

    private func setupMenuBarItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem?.button else {
            log.error("Failed to create NSStatusItem button")
            return
        }

        button.image = NSImage(systemSymbolName: "checkmark.circle.fill",
                               accessibilityDescription: "Glide")
        button.toolTip = "Glide"
        statusItem?.menu = buildMenu()
        log.info("Menu bar item created")
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        let openItem = NSMenuItem(
            title: "Open Glide",
            action: #selector(openMainWindow),
            keyEquivalent: "g"
        )
        openItem.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(openItem)

        menu.addItem(NSMenuItem(
            title: "Toggle Panel",
            action: #selector(togglePanel),
            keyEquivalent: ""
        ))

        menu.addItem(.separator())

        // Live task summary — updated via .glideTaskCountChanged notification
        let item = NSMenuItem(title: "No tasks due today", action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
        summaryItem = item

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Settings…",
            action: #selector(openSettings),
            keyEquivalent: ","
        ))

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(
            title: "Quit Glide",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        return menu
    }

    // MARK: - Actions

    @objc func openMainWindow() {
        if let existing = NSApp.windows.first(where: {
            $0.title == "Glide" && $0.contentView != nil && !($0 is NSPanel)
        }) {
            existing.makeKeyAndOrderFront(nil)
        } else {
            NotificationCenter.default.post(name: .glideOpenMainWindow, object: nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        log.info("Main window opened")
    }

    @objc private func togglePanel() {
        GlidePanelController.shared.toggle()
        log.info("Panel toggled via menu bar")
    }

    @objc private func openSettings() {
        // Post a notification; GlideApp picks it up and calls openSettings()
        // via @Environment(\.openSettings) — the macOS 14+ approved path.
        NotificationCenter.default.post(name: .glideOpenSettings, object: nil)
    }

    // MARK: - Notifications (UNUserNotificationCenter)

    private func setupNotifications() {
        // Register delegate so banners appear even when app is active
        UNUserNotificationCenter.current().delegate = NotificationManager.shared

        // Request permission and observe task count changes
        Task { @MainActor in
            await NotificationManager.shared.requestPermission()
            await CalendarManager.shared.requestAccessIfNeeded()
        }

        // Observe task-count updates posted by GlidePanelView / ContentView
        taskCountObserver = NotificationCenter.default.addObserver(
            forName: .glideTaskCountChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.updateBadge(from: notification)
        }
    }

    private func updateBadge(from notification: Notification) {
        let today        = notification.userInfo?["today"]        as? Int    ?? 0
        let overdue      = notification.userInfo?["overdue"]      as? Int    ?? 0
        let slotMessage  = notification.userInfo?["slotMessage"]  as? String
        let triggerLevel = notification.userInfo?["triggerLevel"] as? String  // "upcoming" | "imminent"

        // ── Summary text ──────────────────────────────────────────────────────
        // slotMessage already contains the meeting text when triggerLevel is set.
        // For panel-originated posts (no slotMessage), fall back to generic copy.
        if let message = slotMessage {
            summaryItem?.title = message
        } else {
            switch (today, overdue) {
            case (0, 0): summaryItem?.title = "No tasks due today"
            case (_, 0): summaryItem?.title = "\(today) task\(today == 1 ? "" : "s") due today"
            case (0, _): summaryItem?.title = "\(overdue) overdue task\(overdue == 1 ? "" : "s")"
            default:     summaryItem?.title = "\(overdue) overdue · \(today) due today"
            }
        }

        // ── Icon + tint ───────────────────────────────────────────────────────
        // Priority: meeting imminent > meeting upcoming > overdue > normal
        let (symbolName, tintColor): (String, NSColor?) = {
            switch triggerLevel {
            case "imminent":
                return ("calendar.badge.exclamationmark", .systemRed)
            case "upcoming":
                return ("calendar.circle.fill", .systemOrange)
            default:
                return overdue > 0
                    ? ("exclamationmark.circle.fill", .systemRed)
                    : ("checkmark.circle.fill", nil)
            }
        }()

        statusItem?.button?.image = NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: "Glide"
        )
        statusItem?.button?.contentTintColor = tintColor

        log.debug("Badge — level:\(triggerLevel ?? "none") today:\(today) overdue:\(overdue)")
    }

    // MARK: - Phase 8: Settings Restore

    /// Applies the user's saved appearance and gesture sensitivity on every launch.
    private func applyStoredSettings() {
        AppearanceMode.current().apply()
        log.debug("Stored settings applied — appearance: \(AppearanceMode.current().rawValue)")
    }

    // MARK: - Phase 8: Onboarding Gate

    /// Shows the 3-screen onboarding on first launch.
    /// On subsequent launches falls through to the normal Accessibility permission check.
    private func checkOnboardingOrPermission() {
        if !UserDefaults.standard.bool(forKey: "glide.hasCompletedOnboarding") {
            OnboardingWindowController.shared.show { [weak self] in
                UserDefaults.standard.set(true, forKey: "glide.hasCompletedOnboarding")
                self?.requestAccessibilityPermissionIfNeeded()
            }
        } else {
            requestAccessibilityPermissionIfNeeded()
        }
    }

    // MARK: - Accessibility Permission Gate

    private func requestAccessibilityPermissionIfNeeded() {
        if AXIsProcessTrusted() {
            log.info("Accessibility already trusted — starting GestureEngine")
            startGestureEngine()
            return
        }

        log.info("Accessibility not trusted — showing permission onboarding")
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
            as CFDictionary
        AXIsProcessTrustedWithOptions(options)

        AccessibilityPermissionWindowController.shared.show { [weak self] in
            self?.startGestureEngine()
        }
    }

    // MARK: - Gesture + Hotkey + Mouse Edge

    private func startGestureEngine() {
        // Trackpad gesture (primary input — two-finger swipe from left edge)
        GestureEngine.shared.delegate = self
        GestureEngine.shared.configuration = SensitivityPreset.current().configuration
        GestureEngine.shared.start()
        log.info("GestureEngine started — sensitivity: \(SensitivityPreset.current().rawValue)")

        // Global keyboard shortcut (works for all users regardless of input device)
        HotkeyEngine.shared.delegate = self
        HotkeyEngine.shared.start()

        // Mouse left-edge hover (opt-in, on by default — ideal for external mouse users)
        MouseEdgeMonitor.shared.onTrigger = {
            log.info("MouseEdge triggered — toggling panel")
            GlidePanelController.shared.toggle()
        }
        if MouseEdgeMonitor.isStoredEnabled() {
            MouseEdgeMonitor.shared.enable()
        }
    }

    // MARK: - Spotlight

    /// Fetches all tasks on launch and indexes them in CoreSpotlight.
    /// Uses a dedicated ModelContext so we don't share the app's main context.
    private func indexSpotlightOnLaunch() {
        Task { @MainActor in
            let context = ModelContext(ModelContainer.glide)
            let tasks   = (try? context.fetch(FetchDescriptor<GlideTask>())) ?? []
            SpotlightIndexer.shared.indexAll(tasks: tasks)

            // Also reschedule any notifications that may have been missed while app was closed
            NotificationManager.shared.rescheduleAll(tasks: tasks)
            log.info("Launch: indexed \(tasks.count) tasks in Spotlight, rescheduled notifications")
        }
    }
}

// MARK: - GestureEngineDelegate

extension AppDelegate: GestureEngineDelegate {

    func gestureEngineDidTrigger(_ engine: GestureEngine) {
        log.info("Gesture detected — toggling panel")
        GlidePanelController.shared.toggle()
    }
}

// MARK: - HotkeyEngineDelegate

extension AppDelegate: HotkeyEngineDelegate {

    func hotkeyEngineDidTrigger(_ engine: HotkeyEngine) {
        log.info("Global hotkey triggered — toggling panel")
        GlidePanelController.shared.toggle()
    }
}
