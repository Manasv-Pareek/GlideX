import AppKit
import OSLog

private let log = Logger(subsystem: "com.glide.app", category: "MouseEdgeMonitor")

/// Triggers the Glide panel when the mouse cursor dwells at the left screen edge.
///
/// **Why this works for external-mouse users:**
/// Trackpad users trigger via `GestureEngine` (two-finger swipe from left edge).
/// Mouse users can't do that gesture, so this monitor provides the same "reach for
/// the left edge" interaction purely through cursor position — no clicks required.
///
/// **Implementation:**
/// Uses `NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved)`.
/// This does NOT require Accessibility permission and works even when Glide is
/// in the background.  The panel fires after `hoverDelay` seconds of continuous
/// dwell within `edgeThreshold` points of any screen's left edge.
///
/// A short `cooldown` prevents repeated triggers if the user lingers at the edge.
final class MouseEdgeMonitor {

    // MARK: - Singleton

    static let shared = MouseEdgeMonitor()
    private init() {}

    // MARK: - Configuration

    /// Pixels from the left edge that count as "at the edge" (default: 5 pt).
    var edgeThreshold: CGFloat = 5

    /// How long the cursor must stay at the edge before the panel opens (default: 0.35 s).
    var hoverDelay: TimeInterval = 0.35

    /// Minimum time between successive triggers to avoid rapid re-opens (default: 1 s).
    var cooldown: TimeInterval = 1.0

    // MARK: - Callback

    var onTrigger: (() -> Void)?

    // MARK: - Enable / Disable

    private(set) var isEnabled = false

    private static let enabledKey = "glide.mouseEdge.enabled"

    /// Returns the user's stored preference, defaulting to `true` on first launch
    /// so external-mouse users benefit immediately.
    static func isStoredEnabled() -> Bool {
        let ud = UserDefaults.standard
        guard ud.object(forKey: enabledKey) != nil else { return true }
        return ud.bool(forKey: enabledKey)
    }

    func enable() {
        guard !isEnabled else { return }
        isEnabled = true
        UserDefaults.standard.set(true, forKey: Self.enabledKey)
        installMonitor()
        log.info("MouseEdgeMonitor enabled (threshold=\(self.edgeThreshold)pt, delay=\(self.hoverDelay)s)")
    }

    func disable() {
        guard isEnabled else { return }
        isEnabled = false
        UserDefaults.standard.set(false, forKey: Self.enabledKey)
        removeMonitor()
        cancelTimer()
        log.info("MouseEdgeMonitor disabled")
    }

    // MARK: - Private State

    private var monitor:         Any?
    private var hoverTimer:      Timer?
    private var lastTriggerDate: Date = .distantPast

    // MARK: - Monitor Lifecycle

    private func installMonitor() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.handleMouseMoved()
        }
    }

    private func removeMonitor() {
        if let m = monitor { NSEvent.removeMonitor(m) }
        monitor = nil
    }

    // MARK: - Event Handling

    private func handleMouseMoved() {
        // NSEvent.mouseLocation is in AppKit screen coordinates (bottom-left origin).
        if isCursorAtLeftEdge(NSEvent.mouseLocation) {
            guard hoverTimer == nil else { return }  // timer already running
            startTimer()
        } else {
            cancelTimer()
        }
    }

    private func isCursorAtLeftEdge(_ point: NSPoint) -> Bool {
        for screen in NSScreen.screens {
            let frame = screen.frame      // AppKit coords, origin bottom-left
            // Verify cursor is vertically within this screen
            guard point.y >= frame.minY, point.y <= frame.maxY else { continue }
            let localX = point.x - frame.minX
            // localX in [0, edgeThreshold] = at the left edge of this screen
            if localX >= 0, localX <= edgeThreshold { return true }
        }
        return false
    }

    // MARK: - Timer

    private func startTimer() {
        hoverTimer = Timer.scheduledTimer(withTimeInterval: hoverDelay, repeats: false) { [weak self] _ in
            self?.fireTrigger()
        }
    }

    private func cancelTimer() {
        hoverTimer?.invalidate()
        hoverTimer = nil
    }

    private func fireTrigger() {
        hoverTimer = nil

        guard Date.now.timeIntervalSince(lastTriggerDate) >= cooldown else {
            log.debug("MouseEdgeMonitor: cooldown active — skipping trigger")
            return
        }
        lastTriggerDate = .now
        log.info("MouseEdgeMonitor triggered ✓")

        DispatchQueue.main.async { [weak self] in
            self?.onTrigger?()
        }
    }
}
