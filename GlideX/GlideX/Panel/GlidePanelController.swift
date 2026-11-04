import AppKit
import CoreGraphics
import SwiftUI
import SwiftData
import OSLog

/// Singleton that owns GlidePanel and ScrimWindow, drives their animations,
/// and manages the event monitors that dismiss the panel.
///
/// Public API:
/// ```swift
/// GlidePanelController.shared.toggle()           // gesture trigger
/// GlidePanelController.shared.show(animated:)    // programmatic
/// GlidePanelController.shared.hide(animated:)    // programmatic / scrim click / Escape
/// ```
final class GlidePanelController {

    // MARK: - Singleton

    static let shared = GlidePanelController()
    private init() {}

    // MARK: - State

    private(set) var isVisible = false

    /// Set by content views (e.g. `QuickAddBar`) while a `.popover` is open above
    /// the panel — date pickers, priority pickers, etc.
    ///
    /// Popovers render in their own `NSWindow`, entirely separate from `panel`'s
    /// window. The click-outside-dismiss tap below only knows about `panel.frame`,
    /// so without this flag a click inside a popover (which can visually sit
    /// partly or fully outside that frame) looks identical to a genuine
    /// outside-the-panel click and immediately closes the whole panel.
    var isAuxiliaryPresentationOpen = false

    /// The app that was frontmost the moment the panel opened.
    /// Restored when the panel is dismissed so focus returns to where the user was.
    private var previouslyActiveApp: NSRunningApplication?

    // MARK: - Windows (lazy — created on first use)

    private lazy var panel: GlidePanel = {
        let p = GlidePanel()
        // Inject the shared ModelContainer so @Query and @Environment(\.modelContext)
        // work inside GlidePanelView (NSHostingView lives outside a SwiftUI scene).
        p.contentView = GlidePanelHostingView(
            rootView: GlidePanelView()
                .modelContainer(ModelContainer.glide)
        )
        return p
    }()

    private lazy var scrim = ScrimWindow()

    // MARK: - Event Monitors

    private var escapeMonitor:      Any?            // NSEvent global monitor — Escape key
    private var clickDismissTap:    CFMachPort?     // CGEventTap — click-outside dismiss
    private var clickDismissSrc:    CFRunLoopSource?
    private let log = Logger(subsystem: "com.glide.app", category: "GlidePanelController")

    // MARK: - Public API

    func toggle() {
        isVisible ? hide(animated: true) : show(animated: true)
    }

    func show(animated: Bool) {
        guard !isVisible else { return }
        // Snapshot the frontmost app NOW — before the panel appears and potentially
        // shifts macOS's internal focus tracking.
        previouslyActiveApp = NSWorkspace.shared.frontmostApplication
        isVisible = true

        let screen = currentScreen()
        layoutWindows(on: screen, panelVisible: false)

        // ── Order windows: scrim below, panel on top ──────────────────────
        scrim.alphaValue = 0
        scrim.orderFront(nil)
        panel.orderFront(nil)

        // ── Install dismiss monitors ──────────────────────────────────────
        installEventMonitors()

        // ── Animate ───────────────────────────────────────────────────────
        if animated {
            slideIn(on: screen)
            fadeScrimIn()
        } else {
            panel.setFrameOrigin(shownOrigin(on: screen))
            scrim.alphaValue = 1
            panel.makeKey()
        }

        NotificationCenter.default.post(name: .glidePanelDidShow, object: nil)
        log.info("Panel shown on screen \(screen.localizedName, privacy: .public)")
    }

    func hide(animated: Bool) {
        guard isVisible else { return }
        isVisible = false
        isAuxiliaryPresentationOpen = false

        removeEventMonitors()

        // Return focus to whichever app was frontmost when the panel opened.
        // Do this immediately (before animations) so the user can interact with
        // their previous app right away — the slide-out plays in the background.
        // Skip if the previous app was Glide itself (e.g. panel opened from main window).
        if let app = previouslyActiveApp,
           app.bundleIdentifier != Bundle.main.bundleIdentifier {
            app.activate()
        }
        previouslyActiveApp = nil

        if animated {
            slideOut()
            fadeScrimOut()
        } else {
            panel.orderOut(nil)
            scrim.orderOut(nil)
        }

        log.info("Panel hidden")
    }

    // MARK: - Animations

    // Show: spring slide from off-screen left → left edge of visible frame.
    private func slideIn(on screen: NSScreen) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.46
            ctx.timingFunction = CAMediaTimingFunction(
                controlPoints: 0.34, 1.22, 0.64, 1.0
            )
            panel.animator().setFrameOrigin(shownOrigin(on: screen))
        }, completionHandler: { [weak self] in
            self?.panel.makeKey()  // make key after animation so clicks work reliably
        })
    }

    // Hide: ease-in slide back off screen, then order out when done.
    private func slideOut() {
        let hiddenX = hiddenOriginX()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.30
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrameOrigin(NSPoint(x: hiddenX, y: panel.frame.minY))
        } completionHandler: { [weak self] in
            self?.panel.orderOut(nil)
        }
    }

    private func fadeScrimIn() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            scrim.animator().alphaValue = 1
        }
    }

    private func fadeScrimOut() {
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            scrim.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            self?.scrim.orderOut(nil)
        }
    }

    // MARK: - Layout

    /// Positions panel and scrim for `screen`.
    /// `panelVisible: false` places the panel off-screen left, ready to slide in.
    private func layoutWindows(on screen: NSScreen, panelVisible: Bool) {
        let vf = screen.visibleFrame

        // Panel: full visible-frame height, flush with the left edge (or hidden).
        let originX: CGFloat = panelVisible ? vf.minX : hiddenOriginX(for: screen)
        let panelFrame = NSRect(
            x:      originX,
            y:      vf.minY,
            width:  GlidePanel.width,
            height: vf.height
        )
        panel.setFrame(panelFrame, display: false)

        // Scrim: full screen.frame (covers menu bar area too, for visual completeness).
        scrim.setFrame(screen.frame, display: false)
    }

    // MARK: - Geometry Helpers

    private func shownOrigin(on screen: NSScreen) -> NSPoint {
        NSPoint(x: screen.visibleFrame.minX, y: screen.visibleFrame.minY)
    }

    /// X at which the panel is fully off-screen to the left, with 8pt buffer
    /// so its shadow (which extends beyond the frame) is also hidden.
    private func hiddenOriginX(for screen: NSScreen? = nil) -> CGFloat {
        let s = screen ?? currentScreen()
        return s.visibleFrame.minX - GlidePanel.width - 8
    }

    // MARK: - Screen Detection

    /// Returns the screen that contains the mouse cursor.
    private func currentScreen() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouse) }
            ?? NSScreen.main
            ?? NSScreen.screens[0]
    }

    // MARK: - Event Monitors

    private func installEventMonitors() {
        // ── Escape key (NSEvent global monitor is fine for keyboard) ─────────
        escapeMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return }
            if event.keyCode == 53 { self.hide(animated: true) }
        }

        // ── Click-outside dismiss (CGEventTap) ────────────────────────────────
        // NSEvent.addGlobalMonitorForEvents does NOT reliably receive mouse events
        // from other processes — macOS blocks them at a privacy boundary (same reason
        // GestureEngine uses CGEventTap for gesture detection).
        // A cgSessionEventTap operates below that boundary and sees every click
        // system-wide, including inside full-screen app Spaces.
        let mask: CGEventMask = (1 << CGEventType.leftMouseDown.rawValue)
                              | (1 << CGEventType.rightMouseDown.rawValue)
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        if let tap = CGEvent.tapCreate(
            tap:              .cgSessionEventTap,
            place:            .tailAppendEventTap,   // passive observer — don't block events
            options:          .listenOnly,
            eventsOfInterest: mask,
            callback:         GlidePanelController.clickDismissCallback,
            userInfo:         selfPtr
        ) {
            let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            clickDismissTap = tap
            clickDismissSrc = src
            log.info("Click-dismiss CGEventTap installed")
        } else {
            log.warning("Click-dismiss CGEventTap failed — Accessibility permission not yet granted?")
        }
    }

    /// C-compatible callback for the click-dismiss CGEventTap.
    /// Accesses the controller instance via the `userInfo` pointer (singleton — never nil).
    private static let clickDismissCallback: CGEventTapCallBack = { _, type, event, refcon in
        guard let refcon else { return Unmanaged.passUnretained(event) }

        let ctrl = Unmanaged<GlidePanelController>.fromOpaque(refcon).takeUnretainedValue()

        // Re-enable tap if the system disabled it due to slowness or user input.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = ctrl.clickDismissTap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        guard ctrl.isVisible else { return Unmanaged.passUnretained(event) }

        // Dispatch to main: NSEvent.mouseLocation and hide() must run on the main thread.
        DispatchQueue.main.async {
            guard ctrl.isVisible, !ctrl.isAuxiliaryPresentationOpen else { return }
            // NSEvent.mouseLocation is in AppKit screen coords — same system as panel.frame.
            if !ctrl.panel.frame.contains(NSEvent.mouseLocation) {
                ctrl.hide(animated: true)
            }
        }

        return Unmanaged.passUnretained(event)
    }

    private func removeEventMonitors() {
        if let m = escapeMonitor { NSEvent.removeMonitor(m) }
        escapeMonitor = nil

        if let tap = clickDismissTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let src = clickDismissSrc {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
            }
        }
        clickDismissTap = nil
        clickDismissSrc = nil
    }

    // MARK: - Content Replacement (Phase 5)

    /// Swap the panel's SwiftUI content view. Called by Phase 5 once the
    /// real GlidePanelView is ready, so the placeholder is replaced in-place.
    func setContentView<V: View>(_ view: V) {
        panel.contentView = NSHostingView(rootView: view)
    }
}
