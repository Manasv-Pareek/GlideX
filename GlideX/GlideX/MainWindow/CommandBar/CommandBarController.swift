import AppKit
import SwiftUI
import SwiftData
import OSLog

/// Manages the floating ⌘K command palette window.
///
/// The panel is centered on the key window each time it's shown.
/// Callbacks from `CommandBarView` route selection back through
/// the `ContentView` environment via `NotificationCenter`.
final class CommandBarController {

    // MARK: - Singleton

    static let shared = CommandBarController()
    private init() {}

    // MARK: - State

    private var window: NSPanel?
    private let log = Logger(subsystem: "com.glide.app", category: "CommandBarController")

    // MARK: - Public API

    func show(
        onSelectTask:    @escaping (GlideTask) -> Void = { _ in },
        onSelectProject: @escaping (Project)   -> Void = { _ in },
        onSelectSmart:   @escaping (SmartList) -> Void = { _ in }
    ) {
        let panel = window ?? makePanel()
        window    = panel

        // Rebuild content with fresh callbacks each show
        let content = CommandBarView(
            onSelectTask:    onSelectTask,
            onSelectProject: onSelectProject,
            onSelectSmart:   onSelectSmart,
            onDismiss:       { [weak self] in self?.hide() }
        )
        .modelContainer(ModelContainer.glide)

        let hosting = NSHostingView(rootView: content)
        panel.contentView = hosting
        let fit = hosting.fittingSize
        panel.setContentSize(NSSize(
            width:  580,
            height: min(max(fit.height, 100), 520)
        ))

        centerOnKeyWindow(panel)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        log.info("Command bar shown")
    }

    func hide() {
        window?.orderOut(nil)
        log.info("Command bar hidden")
    }

    // MARK: - Window Construction

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel            = true
        panel.level                      = .modalPanel
        panel.collectionBehavior         = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque                   = false
        panel.backgroundColor            = .clear
        panel.hasShadow                  = false  // shadow in CommandBarView
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility            = .hidden
        panel.isMovable                  = false
        panel.isReleasedWhenClosed       = false

        // Dismiss on click-outside
        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            self?.hide()
        }

        return panel
    }

    private func centerOnKeyWindow(_ panel: NSPanel) {
        guard let keyWindow = NSApp.keyWindow ?? NSApp.mainWindow else {
            panel.center(); return
        }
        let kf     = keyWindow.frame
        let pf     = panel.frame
        let origin = NSPoint(
            x: kf.midX - pf.width  / 2,
            y: kf.midY + kf.height * 0.1  // slightly above centre feels more natural
        )
        panel.setFrameOrigin(origin)
    }
}

