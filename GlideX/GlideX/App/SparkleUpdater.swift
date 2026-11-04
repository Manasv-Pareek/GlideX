import Combine

/// Stub auto-updater — compiles with no external dependencies.
///
/// To enable real Sparkle auto-updates:
///   1. File ▸ Add Package Dependencies…
///      https://github.com/sparkle-project/Sparkle  (version 2.x)
///      Add "Sparkle" library to the GlideX target.
///   2. Replace the body of this class with:
///
///      private let controller = SPUStandardUpdaterController(
///          startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
///
///      func checkForUpdates() { controller.checkForUpdates(nil) }
///
///      And import Sparkle at the top.
@MainActor
final class SparkleUpdater: ObservableObject {

    static let shared = SparkleUpdater()

    /// Stays false until Sparkle is wired up.
    @Published private(set) var canCheckForUpdates = false

    private init() {}

    func checkForUpdates() {
        // No-op until Sparkle package is added (see instructions above).
    }
}
