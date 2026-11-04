import AppKit
import SwiftUI

/// NSHostingView subclass that passes the first mouse click directly to SwiftUI content
/// instead of consuming it to activate the window first.
final class GlidePanelHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Non-activating floating NSPanel that slides in from the left edge of the screen.
///
/// Design decisions:
/// - `.nonactivatingPanel` — floats over all apps without stealing keyboard focus
///   from whatever the user is currently working in.
/// - `.fullSizeContentView` — content extends under the (hidden) title bar so
///   the SwiftUI view owns the entire frame rectangle.
/// - `hasShadow = true` + `isOpaque = false` + clear background — lets macOS render
///   the drop-shadow around the content view's non-transparent region. Combine with
///   a rounded-corner content view for a shaped shadow.
/// - `isMovable = false` — the panel is always docked to the left edge; dragging
///   would break the layout logic in GlidePanelController.
final class GlidePanel: NSPanel {

    // MARK: - Dimensions

    static let width: CGFloat = 340

    // MARK: - Init

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        configure()
    }

    // MARK: - Configuration

    private func configure() {
        // Float over all application windows without joining the normal window stack.
        isFloatingPanel   = true
        level             = .floating

        // Appear on every Space and inside full-screen apps.
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // Transparent chrome so the SwiftUI view defines the visual appearance.
        isOpaque                     = false
        backgroundColor              = .clear
        titlebarAppearsTransparent   = true
        titleVisibility              = .hidden

        // macOS renders the shadow around the non-transparent pixels in the content.
        hasShadow = true

        // Never deactivate when the user clicks into another app.
        hidesOnDeactivate = false

        // The panel is always positioned by GlidePanelController; no manual dragging.
        isMovable = false

        // Keep the NSPanel in memory across show/hide cycles.
        isReleasedWhenClosed = false

        // Prevent the panel from appearing in the Window menu or Mission Control.
        setFrameAutosaveName("")
    }

    // MARK: - Focus

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Forward mouse-down events to the content view so SwiftUI buttons
    /// fire on the first click without needing a prior key-window tap.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .leftMouseDown, !isKeyWindow {
            makeKey()
        }
        super.sendEvent(event)
    }
}
