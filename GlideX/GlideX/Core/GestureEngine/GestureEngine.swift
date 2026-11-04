import AppKit
import CoreGraphics
import OSLog

// MARK: - Delegate

/// Receives gesture notifications — always called on the main thread.
protocol GestureEngineDelegate: AnyObject {
    func gestureEngineDidTrigger(_ engine: GestureEngine)
}

// MARK: - Engine

/// Detects a two-finger right-swipe that starts at the left physical edge of the trackpad.
///
/// **Why CGEventTap (not NSEvent global monitors):**
/// `NSEvent.addGlobalMonitorForEvents` does NOT receive gesture events from other
/// processes — macOS blocks them at a privacy boundary before global monitor delivery.
/// CGEventTap operates at `cgSessionEventTap`, which is below that boundary and
/// receives all session events system-wide.
///
/// **Two-event strategy:**
/// The tap intercepts both `kCGEventGesture` (type 29) and `kCGEventScrollWheel`:
/// - Gesture events carry `NSTouch` data and are the only events where
///   `touches(matching:in:)` is valid (calling it on ScrollWheel crashes on macOS 15+).
///   They update a cached "is leftmost finger at left trackpad edge?" flag.
/// - Scroll events run the swipe state machine and read that cached flag.
///
/// **Fallback:** when no gesture event has been seen recently (external mouse,
/// Magic Mouse), the scroll state machine falls back to checking the screen cursor.
///
/// Requirements: `AXIsProcessTrusted()` must return `true` before calling `start()`.
final class GestureEngine {

    // MARK: - Singleton

    static let shared = GestureEngine()
    private init() {}

    // MARK: - Public

    weak var delegate: GestureEngineDelegate?
    var configuration = GestureConfiguration()
    var isRunning: Bool { eventTap != nil }

    func start() {
        guard !isRunning else { return }
        guard AXIsProcessTrusted() else {
            log.warning("start() called before Accessibility was granted — aborting")
            return
        }
        installTap()
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
        }
        eventTap      = nil
        runLoopSource = nil
        state         = .idle
        log.info("GestureEngine stopped")
    }

    // MARK: - Private State

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var state: TrackingState = .idle
    private var lastTriggerDate: Date = .distantPast
    private let log = Logger(subsystem: "com.glide.app", category: "GestureEngine")

    // Finger-position cache updated by gesture events intercepted via CGEventTap.
    // Gesture events always arrive before their associated scroll events.
    private var cachedTouchAtLeftEdge: Bool = false
    private var cachedTouchTimestamp:  Date = .distantPast

    // MARK: - Tap Installation

    private func installTap() {
        // Tap gesture events (type 29) AND scroll events in a single tap.
        // kCGEventGesture = 29 — not a named CGEventType case, use raw value.
        let gestureBit: CGEventMask = 1 << 29
        let scrollBit:  CGEventMask = 1 << CGEventMask(CGEventType.scrollWheel.rawValue)
        let mask = gestureBit | scrollBit

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap:              .cgSessionEventTap,
            place:            .headInsertEventTap,
            options:          .defaultTap,
            eventsOfInterest: mask,
            callback:         GestureEngine.tapCallback,
            userInfo:         selfPtr
        ) else {
            log.error("CGEventTapCreate returned nil — is Accessibility permission granted?")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap      = tap
        self.runLoopSource = source
        log.info("CGEventTap installed (gesture + scroll) ✓")
    }

    // MARK: - C-Compatible Static Callback

    private static let tapCallback: CGEventTapCallBack = { proxy, type, event, refcon in
        guard let refcon else { return Unmanaged.passUnretained(event) }
        let engine = Unmanaged<GestureEngine>.fromOpaque(refcon).takeUnretainedValue()
        return engine.handle(proxy: proxy, type: type, event: event)
    }

    // MARK: - Event Dispatch

    @discardableResult
    private func handle(
        proxy: CGEventTapProxy,
        type:  CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {

        // Re-enable if the system disabled the tap.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            log.warning("Event tap was disabled by system — re-enabled")
            return nil
        }

        guard let nsEvent = NSEvent(cgEvent: event) else {
            return Unmanaged.passUnretained(event)
        }

        switch nsEvent.type {

        case .gesture, .beginGesture, .endGesture:
            // ── Touch position update ─────────────────────────────────────
            // These are the ONLY event types where touches(matching:in:) is valid.
            // ScrollWheel events throw NSInternalInconsistencyException on macOS 15+.
            let touches = nsEvent.touches(matching: .touching, in: nil)
            if !touches.isEmpty {
                let leftmostX = touches.map { $0.normalizedPosition.x }.min() ?? 1.0
                let threshold = configuration.trackpadEdgeThreshold
                cachedTouchAtLeftEdge = leftmostX < threshold
                cachedTouchTimestamp  = .now
                log.debug("Touch update: leftmostX=\(leftmostX, privacy: .public) → atEdge=\(self.cachedTouchAtLeftEdge, privacy: .public)")
            }

        case .scrollWheel:
            // ── Swipe state machine ───────────────────────────────────────
            // Reads the touch-edge cache above; never calls touches() here.
            processScrollEvent(nsEvent, cursorLocation: event.location)

        default:
            break
        }

        return Unmanaged.passUnretained(event)
    }

    // MARK: - Gesture State Machine

    private func processScrollEvent(_ event: NSEvent, cursorLocation: CGPoint) {
        let phase = event.phase

        // Normalise delta so > 0 = fingers moving rightward.
        // isDirectionInvertedFromDevice == true  (natural scroll ON):  deltaX > 0 = rightward ✓
        // isDirectionInvertedFromDevice == false (natural scroll OFF): deltaX > 0 = leftward → negate
        let rightwardDelta: CGFloat = event.isDirectionInvertedFromDevice
            ? event.scrollingDeltaX
            : -event.scrollingDeltaX

        switch state {

        case .idle:
            guard phase.contains(.began) || phase.contains(.mayBegin) else { return }
            guard isTouchAtLeftTrackpadEdge(fallbackCursor: cursorLocation) else { return }
            guard !isInCooldown() else {
                log.debug("Cooldown active — skipping gesture start")
                return
            }

            state = .tracking(origin: cursorLocation, cumulativeDelta: 0, startTime: .now)
            log.debug("Tracking started — fingers at trackpad left edge")

        case .tracking(let origin, let cumDelta, let startTime):

            guard !phase.contains(.ended), !phase.contains(.cancelled) else {
                log.debug("Gesture ended without trigger (Δ=\(cumDelta, privacy: .public)pt)")
                state = .idle
                return
            }

            if rightwardDelta < -12 {
                log.debug("Tracking cancelled — reversed direction")
                state = .idle
                return
            }

            let newDelta = cumDelta + max(rightwardDelta, 0)
            let elapsed  = Date.now.timeIntervalSince(startTime)
            let velocity = elapsed > 0 ? Double(newDelta) / elapsed : 0

            log.debug("Tracking: Δ=\(Int(newDelta), privacy: .public)pt  v=\(Int(velocity), privacy: .public)pt/s")

            if newDelta  >= configuration.minimumDelta,
               velocity  >= Double(configuration.minimumVelocity) {
                fireTrigger(origin: origin)
            } else {
                state = .tracking(origin: origin, cumulativeDelta: newDelta, startTime: startTime)
            }
        }
    }

    // MARK: - Trigger

    private func fireTrigger(origin: CGPoint) {
        state           = .idle
        lastTriggerDate = .now
        log.info("Gesture triggered ✓  origin=(\(Int(origin.x), privacy: .public), \(Int(origin.y), privacy: .public))")

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.gestureEngineDidTrigger(self)
        }
    }

    // MARK: - Edge Detection

    /// Returns `true` if fingers are at the left physical trackpad edge.
    ///
    /// Primary: reads from `cachedTouchAtLeftEdge`, set by gesture events in the tap.
    /// Gesture events always precede their associated scroll events so the cache is
    /// already populated by the time `.began` scroll arrives.
    ///
    /// Fallback: no gesture data seen in the last 750 ms (external mouse or Magic Mouse) →
    /// check if the screen cursor is within `edgeThreshold` of the left edge of any screen.
    private func isTouchAtLeftTrackpadEdge(fallbackCursor: CGPoint) -> Bool {
        let age = Date.now.timeIntervalSince(cachedTouchTimestamp)

        if age < 0.75 {
            log.debug("Edge check: cachedAtEdge=\(self.cachedTouchAtLeftEdge, privacy: .public) (\(Int(age * 1000), privacy: .public)ms ago)")
            return cachedTouchAtLeftEdge
        }

        // Stale / no gesture data — fall back to screen cursor position.
        log.debug("No recent touch data (age=\(Int(age), privacy: .public)s) — cursor fallback")
        let threshold = configuration.edgeThreshold
        for screen in NSScreen.screens {
            let localX = fallbackCursor.x - screen.frame.minX
            if localX >= 0, fallbackCursor.x <= screen.frame.maxX {
                return localX < threshold
            }
        }
        return fallbackCursor.x < threshold
    }

    private func isInCooldown() -> Bool {
        Date.now.timeIntervalSince(lastTriggerDate) < configuration.cooldownInterval
    }
}

// MARK: - Tracking State

private enum TrackingState {
    case idle
    case tracking(origin: CGPoint, cumulativeDelta: CGFloat, startTime: Date)
}
