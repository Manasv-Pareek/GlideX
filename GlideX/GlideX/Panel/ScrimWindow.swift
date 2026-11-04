import AppKit

/// Full-screen dark overlay that sits immediately behind GlidePanel.
///
/// Responsibilities:
/// 1. Provides the subtle visual darkening effect behind the panel.
/// 2. Intercepts mouse clicks outside the panel and forwards them to
///    `GlidePanelController.shared.hide(animated:)`.
///
/// Window level is one step below GlidePanel's `.floating` level so it appears
/// above normal app windows but always behind the panel itself.
final class ScrimWindow: NSWindow {

    // MARK: - Init

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        configure()
    }

    // MARK: - Configuration

    private func configure() {
        // One level below GlidePanel (.floating = 3) so it sits between
        // app windows (0) and the panel (3).
        level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue - 1)

        isOpaque         = false
        hasShadow        = false
        backgroundColor  = .clear

        // Must receive mouse events so clicks dismiss the panel.
        ignoresMouseEvents = false

        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isReleasedWhenClosed = false

        contentView = ScrimContentView()
    }
}

// MARK: - Scrim Content View

/// Draws the dark overlay and routes clicks to the panel controller.
private final class ScrimContentView: NSView {

    // MARK: - Properties

    private let overlayColor = NSColor.black.withAlphaComponent(0.28)

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        overlayColor.setFill()
        dirtyRect.fill()
    }

    // MARK: - Hit Testing

    /// Accept clicks anywhere on the scrim (needed because the view is inside
    /// a borderless, non-titled window that would otherwise ignore mouse events).
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        GlidePanelController.shared.hide(animated: true)
    }

    // Also dismiss on right-click so context menus don't leave the scrim orphaned.
    override func rightMouseDown(with event: NSEvent) {
        GlidePanelController.shared.hide(animated: true)
    }
}
