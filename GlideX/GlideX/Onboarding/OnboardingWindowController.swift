import AppKit
import SwiftUI

/// Singleton window controller that presents the 3-screen onboarding flow.
///
/// Shown once on first launch (gated by `glide.hasCompletedOnboarding` in UserDefaults).
/// The window is non-resizable and centered on screen.
final class OnboardingWindowController: NSWindowController {

    // MARK: - Singleton

    static let shared = OnboardingWindowController()

    private var onCompletedCallback: (() -> Void)?

    // MARK: - Init

    private override init(window: NSWindow?) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 440),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title                    = "Welcome to Glide"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed     = false
        window.center()

        // Prevent the user from resizing the onboarding window
        window.styleMask.remove(.resizable)

        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("Use OnboardingWindowController.shared")
    }

    // MARK: - Public API

    /// Shows the onboarding flow. `onCompleted` is called when the user finishes all pages.
    func show(onCompleted: @escaping () -> Void) {
        onCompletedCallback = onCompleted

        window?.contentView = NSHostingView(
            rootView: OnboardingView { [weak self] in
                self?.handleCompleted()
            }
        )

        window?.center()
        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Private

    private func handleCompleted() {
        close()
        onCompletedCallback?()
        onCompletedCallback = nil
    }
}
