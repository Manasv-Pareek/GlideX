import Combine
import SwiftUI
import ApplicationServices

/// Three-screen animated onboarding shown on first launch.
///
/// Page 0 — Welcome  : feature highlights
/// Page 1 — Permission: Accessibility access gate (Continue enabled only when granted)
/// Page 2 — Gesture  : animated swipe demo + keyboard tips
///
/// `onCompleted` is called when the user taps "Start Using Glide" on page 2.
struct OnboardingView: View {

    var onCompleted: () -> Void

    @State private var currentPage          = 0
    @State private var isPermissionGranted  = AXIsProcessTrusted()

    private let totalPages = 3

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {

            // ── Page content — macOS-compatible slide pager ───────────────
            // (.page tabViewStyle is iOS-only; use offset-based ZStack instead)
            GeometryReader { geo in
                ZStack {
                    WelcomePage()
                        .offset(x: CGFloat(0 - currentPage) * geo.size.width)
                    PermissionPage(isGranted: $isPermissionGranted)
                        .offset(x: CGFloat(1 - currentPage) * geo.size.width)
                    GesturePage()
                        .offset(x: CGFloat(2 - currentPage) * geo.size.width)
                }
                .animation(.easeInOut(duration: 0.35), value: currentPage)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }

            Divider()

            // ── Navigation footer ─────────────────────────────────────────
            HStack(alignment: .center) {
                // Back
                Button("Back") {
                    withAnimation { currentPage -= 1 }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .opacity(currentPage > 0 ? 1 : 0)
                .disabled(currentPage == 0)

                Spacer()

                // Page dots
                HStack(spacing: 8) {
                    ForEach(0..<totalPages, id: \.self) { index in
                        Circle()
                            .fill(index == currentPage
                                  ? Color.accentColor
                                  : Color.secondary.opacity(0.35))
                            .frame(width: 7, height: 7)
                            .animation(.spring(duration: 0.3), value: currentPage)
                    }
                }

                Spacer()

                // Continue / Start
                let isLast    = currentPage == totalPages - 1
                let isBlocked = currentPage == 1 && !isPermissionGranted

                Button(isLast ? "Start Using Glide" : "Continue") {
                    if isLast {
                        onCompleted()
                    } else {
                        withAnimation { currentPage += 1 }
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isBlocked)
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
        }
        .frame(width: 520, height: 440)
    }
}

// MARK: - Page 1: Welcome

private struct WelcomePage: View {

    var body: some View {
        VStack(spacing: 22) {
            // App icon graphic
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.blue, .blue.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 86, height: 86)
                    .shadow(color: .blue.opacity(0.35), radius: 14, y: 6)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(spacing: 8) {
                Text("Welcome to Glide")
                    .font(.largeTitle.bold())
                Text("Your smart task companion, always a swipe away.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Feature rows
            VStack(alignment: .leading, spacing: 14) {
                FeatureRow(
                    icon: "hand.draw", color: .blue,
                    title: "Left-edge swipe",
                    subtitle: "Open your task panel instantly from any app"
                )
                FeatureRow(
                    icon: "text.cursor", color: .purple,
                    title: "Natural language",
                    subtitle: "Type \"Call mom tomorrow high\" to add a task"
                )
                FeatureRow(
                    icon: "menubar.rectangle", color: .orange,
                    title: "Lives in the menu bar",
                    subtitle: "No Dock icon, no clutter — always within reach"
                )
            }
            .padding(.horizontal, 8)
        }
        .padding(32)
    }
}

// MARK: - Page 2: Accessibility Permission

private struct PermissionPage: View {

    @Binding var isGranted: Bool

    private let pollTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 22) {
            // Animated / success icon
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green.opacity(0.12) : Color.blue.opacity(0.12))
                    .frame(width: 88, height: 88)
                    .scaleEffect(isGranted ? 1 : pulseScale)
                    .animation(
                        isGranted ? .default
                                  : .easeInOut(duration: 1.4).repeatForever(autoreverses: true),
                        value: pulseScale
                    )

                Image(systemName: isGranted ? "checkmark.circle.fill" : "hand.raised.fill")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(isGranted ? .green : .blue)
                    .animation(.spring(duration: 0.4), value: isGranted)
            }
            .onAppear { if !isGranted { pulseScale = 1.15 } }

            VStack(spacing: 8) {
                Text(isGranted ? "Permission Granted!" : "Accessibility Access Needed")
                    .font(.title2.bold())
                    .animation(.spring(duration: 0.4), value: isGranted)

                Text(
                    "Glide reads low-level input events via macOS Accessibility APIs " +
                    "to detect your left-edge trackpad swipe.\n\n" +
                    "No personal data is ever collected or transmitted."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }

            if !isGranted {
                Button("Open Privacy & Security Settings") {
                    guard let url = URL(
                        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                    ) else { return }
                    NSWorkspace.shared.open(url)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            Group {
                if isGranted {
                    Label("All set! Click Continue.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Text("Waiting for permission… Continue unlocks once access is granted.")
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.callout)
            .multilineTextAlignment(.center)
            .animation(.spring(duration: 0.4), value: isGranted)
        }
        .padding(32)
        .onReceive(pollTimer) { _ in
            let trusted = AXIsProcessTrusted()
            if trusted != isGranted { isGranted = trusted }
        }
    }
}

// MARK: - Page 3: Try the Gesture

private struct GesturePage: View {

    @State private var handOffset: CGFloat = -40

    var body: some View {
        VStack(spacing: 22) {

            gestureAnimation

            VStack(spacing: 8) {
                Text("You're All Set!")
                    .font(.largeTitle.bold())

                Text("Swipe right from the **left edge** of your trackpad to open Glide anytime, from any app.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Quick tips
            VStack(alignment: .leading, spacing: 10) {
                TipRow(icon: "escape",       text: "Press Escape or click outside to close the panel")
                TipRow(icon: "command",      text: "⌘⇧G opens the full main window from the menu bar")
                TipRow(icon: "magnifyingglass", text: "⌘K opens the command palette in the main window")
            }
            .padding(.horizontal, 16)
        }
        .padding(32)
    }

    // Animated swipe demo — hand slides from the edge rightward, then repeats
    private var gestureAnimation: some View {
        ZStack(alignment: .leading) {
            // Background pill
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.blue.opacity(0.07))
                .frame(width: 220, height: 76)

            // Left edge strip (represents the screen edge)
            RoundedRectangle(cornerRadius: 3)
                .fill(
                    LinearGradient(
                        colors: [.blue, .blue.opacity(0.3)],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .frame(width: 4, height: 52)
                .padding(.leading, 14)

            // Hand + arrow
            HStack(spacing: 4) {
                Spacer().frame(width: 30)
                Image(systemName: "hand.point.right.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(.primary.opacity(0.8))
                    .offset(x: handOffset)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.blue)
                    .offset(x: handOffset)
                    .opacity(handOffset > -15 ? 1 : 0)
            }
        }
        .frame(width: 220, height: 76)
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.1)
                .repeatForever(autoreverses: true)
                .delay(0.2)
            ) {
                handOffset = 24
            }
        }
    }
}

// MARK: - Shared Sub-views

private struct FeatureRow: View {
    let icon:     String
    let color:    Color
    let title:    String
    let subtitle: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

private struct TipRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(width: 20, alignment: .center)
            Text(text)
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

// MARK: - Preview

#Preview {
    OnboardingView(onCompleted: {})
}
