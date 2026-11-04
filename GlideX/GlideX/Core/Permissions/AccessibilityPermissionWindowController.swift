import AppKit
import SwiftUI

/// Singleton window controller that presents the Accessibility permission
/// onboarding. Reuses the same NSWindow across multiple show/close cycles.
final class AccessibilityPermissionWindowController: NSWindowController {

    // MARK: - Singleton

    static let shared = AccessibilityPermissionWindowController()

    // Stored so the callback survives until the window closes.
    private var onGrantedCallback: (() -> Void)?

    // MARK: - Init

    private override init(window: NSWindow?) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 1),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Welcome to Glide"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError("Use AccessibilityPermissionWindowController.shared") }

    // MARK: - Public API

    /// Shows the onboarding window. `onGranted` is called after permission is confirmed.
    func show(onGranted: @escaping () -> Void) {
        onGrantedCallback = onGranted

        // Re-build the SwiftUI content so the callback is fresh.
        window?.contentView = NSHostingView(
            rootView: AccessibilityPermissionView {
                [weak self] in
                self?.handleGranted()
            }
            .frame(minWidth: 440)
        )
        window?.setContentSize(window?.contentView?.fittingSize ?? NSSize(width: 440, height: 360))
        window?.center()

        showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - Private

    private func handleGranted() {
        close()
        onGrantedCallback?()
        onGrantedCallback = nil
    }
}
