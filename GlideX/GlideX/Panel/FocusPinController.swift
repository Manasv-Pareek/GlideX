import AppKit
import SwiftUI
import SwiftData
import OSLog

/// Manages the small always-on-top floating panel that shows pinned tasks.
///
/// The widget lives at `NSWindow.Level.floating + 1` so it stays visible
/// above all app windows, including the Glide panel itself.
///
/// Position: lower-left corner of the screen containing the mouse cursor,
/// 12pt from the left edge and just above the Dock / visible-frame floor.
///
/// Lifecycle:
/// - `show()` — creates the window lazily and orders it front
/// - `hide()` — orders it out (window is kept in memory for fast re-show)
/// - `FocusPinView` calls `hide()` automatically when all pins are cleared
final class FocusPinController {

    // MARK: - Singleton

    static let shared = FocusPinController()
    private init() {}

    // MARK: - State

    private var window: NSPanel?
    private let log = Logger(subsystem: "com.glide.app", category: "FocusPinController")

    // MARK: - Public API

    func show() {
        if window == nil { window = makeWindow() }
        positionWindow()
        window?.orderFront(nil)
        log.info("Focus-pin widget shown")
    }

    func hide() {
        window?.orderOut(nil)
        log.info("Focus-pin widget hidden")
    }

    func toggle() {
        guard let w = window else { show(); return }
        w.isVisible ? hide() : show()
    }

    // MARK: - Window Construction

    private func makeWindow() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel            = true
        panel.level                      = NSWindow.Level(
            rawValue: NSWindow.Level.floating.rawValue + 1
        )
        panel.collectionBehavior         = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isOpaque                   = false
        panel.backgroundColor            = .clear
        panel.hasShadow                  = false   // shadow is baked into FocusPinView
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility            = .hidden
        panel.isMovable                  = true    // user can drag the widget anywhere
        panel.isReleasedWhenClosed       = false

        let rootView = FocusPinView()
            .modelContainer(ModelContainer.glide)

        let hosting = NSHostingView(rootView: rootView)
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)

        return panel
    }

    // MARK: - Positioning

    private func positionWindow() {
        guard let w = window else { return }

        // Resize to fit current content
        if let hosting = w.contentView {
            w.setContentSize(hosting.fittingSize)
        }

        // Place at lower-left of the screen containing the cursor
        let screen = (NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
                      ?? NSScreen.main
                      ?? NSScreen.screens[0])
        let vf     = screen.visibleFrame
        let origin = NSPoint(x: vf.minX + 12, y: vf.minY + 12)
        w.setFrameOrigin(origin)
    }
}
