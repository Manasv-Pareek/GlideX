import SwiftUI
import ApplicationServices
import Combine

/// Onboarding screen shown when Accessibility permission hasn't been granted yet.
/// Polls `AXIsProcessTrusted()` every second and auto-dismisses on success.
struct AccessibilityPermissionView: View {

    // Passed in from the window controller so it can close itself.
    var onGranted: () -> Void

    @State private var isGranted = false
    @State private var pulseScale: CGFloat = 1.0

    private let pollTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 28) {
            iconView
            textContent
            actionButtons
            statusRow
        }
        .padding(40)
        .frame(width: 440)
        .onReceive(pollTimer) { _ in
            checkPermission()
        }
    }

    // MARK: - Subviews

    private var iconView: some View {
        ZStack {
            Circle()
                .fill(.blue.opacity(0.12))
                .frame(width: 80, height: 80)
                .scaleEffect(pulseScale)
                .animation(
                    .easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                    value: pulseScale
                )

            Image(systemName: "hand.raised.fill")
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(.blue)
        }
        .onAppear { pulseScale = 1.15 }
    }

    private var textContent: some View {
        VStack(spacing: 10) {
            Text("Glide needs Accessibility access")
                .font(.title2.bold())

            Text(
                "To detect your left-edge trackpad gesture, Glide reads " +
                "low-level input events via macOS Accessibility APIs.\n\n" +
                "No personal data is collected or transmitted."
            )
            .font(.body)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button("Open Privacy & Security Settings") {
                openPrivacySettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button("Why does Glide need this?") {
                // Phase 8: open help popover / link to docs
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .font(.callout)
        }
    }

    private var statusRow: some View {
        Group {
            if isGranted {
                Label("Permission granted — launching Glide!", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.callout.bold())
                    .transition(.scale.combined(with: .opacity))
            } else {
                Text("Waiting for permission…")
                    .foregroundStyle(.tertiary)
                    .font(.callout)
            }
        }
        .animation(.spring(duration: 0.4), value: isGranted)
        .frame(height: 24)
    }

    // MARK: - Helpers

    private func checkPermission() {
        guard AXIsProcessTrusted(), !isGranted else { return }
        isGranted = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            onGranted()
        }
    }

    private func openPrivacySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}

#Preview {
    AccessibilityPermissionView(onGranted: {})
}
