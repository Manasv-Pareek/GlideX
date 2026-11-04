import SwiftUI
import AppKit

/// Detects a two-finger downward trackpad swipe over the attached view and invokes
/// a closure. Distinguishes real trackpad gestures from scroll-wheel mice via
/// `hasPreciseScrollingDeltas`, so it never fires for a regular mouse scroll.
///
/// This is a light, view-scoped alternative to `GestureEngine` (which needs
/// Accessibility permission and taps events system-wide via `CGEventTap`).
/// `TrackpadSwipeCatcher` is a plain `NSView` in the SwiftUI hierarchy — it only
/// sees scroll events while the cursor is directly over it, no permissions needed.
///
/// **Known limitation:** because SwiftUI's `.background()` places this view as a
/// *sibling* behind the foreground content rather than an ancestor, it will not
/// receive events while the cursor is over another view that itself handles
/// scroll (e.g. mid-swipe directly on top of the `TextField`). Attach it to
/// padding/icon regions of a control for reliable pickup, as done in
/// `QuickAddBar.inputRow`.
struct TrackpadSwipeCatcher: NSViewRepresentable {
    /// Minimum cumulative downward scroll delta (points) required to fire.
    var threshold: CGFloat = 45
    var onSwipeDown: () -> Void

    func makeNSView(context: Context) -> SwipeCatcherNSView {
        let view = SwipeCatcherNSView()
        view.threshold   = threshold
        view.onSwipeDown = onSwipeDown
        return view
    }

    func updateNSView(_ nsView: SwipeCatcherNSView, context: Context) {
        nsView.threshold   = threshold
        nsView.onSwipeDown = onSwipeDown
    }
}

final class SwipeCatcherNSView: NSView {
    var threshold: CGFloat = 45
    var onSwipeDown: (() -> Void)?

    private var cumulativeY: CGFloat = 0
    private var didTrigger  = false

    override func scrollWheel(with event: NSEvent) {
        // Only react to trackpad gestures — scroll-wheel mice report imprecise deltas.
        guard event.hasPreciseScrollingDeltas else {
            nextResponder?.scrollWheel(with: event)
            return
        }

        if event.phase.contains(.began) {
            cumulativeY = 0
            didTrigger  = false
        }

        // Normalise so > 0 = fingers moving downward, matching GestureEngine's
        // handling of `isDirectionInvertedFromDevice` for the X axis.
        let downwardDelta: CGFloat = event.isDirectionInvertedFromDevice
            ? event.scrollingDeltaY
            : -event.scrollingDeltaY
        cumulativeY += downwardDelta

        if !didTrigger, cumulativeY >= threshold {
            didTrigger = true
            onSwipeDown?()
        }

        if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            cumulativeY = 0
            didTrigger  = false
        }
    }
}

// MARK: - View Modifier Convenience

extension View {
    /// Attaches an invisible trackpad-swipe-down catcher behind this view.
    func onTrackpadSwipeDown(threshold: CGFloat = 45, perform action: @escaping () -> Void) -> some View {
        background(TrackpadSwipeCatcher(threshold: threshold, onSwipeDown: action))
    }
}
