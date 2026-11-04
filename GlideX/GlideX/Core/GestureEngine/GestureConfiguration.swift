import CoreGraphics
import Foundation

/// Tunable parameters for the left-edge swipe gesture recognizer.
///
/// Phase 8 maps these to a "Gesture Sensitivity" picker in Settings,
/// offering Low / Medium (default) / High presets.
struct GestureConfiguration {

    // MARK: - Detection Parameters

    /// Maximum x-distance from the left edge of any screen (points).
    /// Used only as fallback when trackpad touch data is unavailable.
    var edgeThreshold: CGFloat = 80

    /// Normalised x-position (0.0 = left physical edge, 1.0 = right edge) below
    /// which a touch must begin on the trackpad to qualify as a left-edge swipe.
    /// 0.15 means the leftmost ~15 % of the trackpad surface.
    var trackpadEdgeThreshold: CGFloat = 0.15

    /// Minimum cumulative rightward scroll delta (points) required before
    /// the gesture fires. Guards against accidental nudges.
    var minimumDelta: CGFloat = 55

    /// Minimum average velocity (points/second) needed to confirm intent.
    /// Separates deliberate swipes from slow accidental pans.
    var minimumVelocity: CGFloat = 350

    /// Dead-time (seconds) between consecutive triggers.
    /// Prevents the panel from toggling twice on a single fast swipe.
    var cooldownInterval: TimeInterval = 0.8

    // MARK: - Init

    init(edgeThreshold: CGFloat = 80,
         trackpadEdgeThreshold: CGFloat = 0.15,
         minimumDelta: CGFloat = 55,
         minimumVelocity: CGFloat = 350,
         cooldownInterval: TimeInterval = 0.8) {
        self.edgeThreshold         = edgeThreshold
        self.trackpadEdgeThreshold = trackpadEdgeThreshold
        self.minimumDelta          = minimumDelta
        self.minimumVelocity       = minimumVelocity
        self.cooldownInterval      = cooldownInterval
    }

    // MARK: - Sensitivity Presets

    /// Harder to trigger — for users who frequently scroll near the left edge.
    static let low = GestureConfiguration(
        edgeThreshold: 55,
        trackpadEdgeThreshold: 0.10,
        minimumDelta: 75,
        minimumVelocity: 480,
        cooldownInterval: 1.0
    )

    /// Balanced default for most users.
    static let medium = GestureConfiguration()

    /// Easy to trigger — for users who want maximum responsiveness.
    static let high = GestureConfiguration(
        edgeThreshold: 110,
        trackpadEdgeThreshold: 0.20,
        minimumDelta: 35,
        minimumVelocity: 220,
        cooldownInterval: 0.6
    )
}

// MARK: - Sensitivity Preset

/// User-facing sensitivity tier. Persisted in UserDefaults under `glide.gestureSensitivity`.
enum SensitivityPreset: String, CaseIterable, Identifiable {
    case low    = "low"
    case medium = "medium"
    case high   = "high"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .low:    return "Low"
        case .medium: return "Medium"
        case .high:   return "High"
        }
    }

    var settingsDescription: String {
        switch self {
        case .low:    return "Harder to trigger — ideal if you frequently scroll near the left edge."
        case .medium: return "Balanced default, recommended for most users."
        case .high:   return "Easy to trigger — best for users who want instant responsiveness."
        }
    }

    var configuration: GestureConfiguration {
        switch self {
        case .low:    return .low
        case .medium: return .medium
        case .high:   return .high
        }
    }

    /// Reads the saved preset from UserDefaults, defaulting to `.medium`.
    static func current() -> SensitivityPreset {
        let raw = UserDefaults.standard.string(forKey: "glide.gestureSensitivity") ?? "medium"
        return SensitivityPreset(rawValue: raw) ?? .medium
    }
}
