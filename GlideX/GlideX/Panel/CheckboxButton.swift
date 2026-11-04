import SwiftUI

/// Animated task-completion toggle.
///
/// Tapping gives a spring bounce, then fills the circle with the task's
/// priority colour and reveals a checkmark.
struct CheckboxButton: View {

    @Binding var isChecked: Bool
    var priority: Priority = .none
    /// Optional callback invoked immediately AFTER the binding is toggled.
    /// Use for side-effects (setting completedAt, saving the context, etc.).
    /// `isChecked` already reflects the new state when this fires.
    var onToggle: (() -> Void)? = nil

    @State private var bounceScale: CGFloat = 1.0

    // MARK: - Body

    var body: some View {
        Button(action: handleTap) {
            ZStack {
                // Invisible filled circle — makes the ENTIRE interior hittable,
                // not just the stroke ring. strokeBorder only renders the outline,
                // so without this fill the interior has no hit-testable pixels.
                Circle()
                    .fill(Color.primary.opacity(0.0001))
                    .frame(width: 44, height: 44)

                // Ring
                Circle()
                    .strokeBorder(ringColor, lineWidth: 1.5)
                    .frame(width: 22, height: 22)

                // Fill + checkmark (visible when checked)
                if isChecked {
                    Circle()
                        .fill(ringColor)
                        .frame(width: 22, height: 22)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))

                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .scaleEffect(bounceScale)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: bounceScale)
            .animation(.spring(response: 0.30, dampingFraction: 0.65), value: isChecked)
        }
        .buttonStyle(.plain)
        .contentShape(Circle())  // keep hit-area circular (clips the 44pt fill to a circle)
    }

    // MARK: - Helpers

    private var ringColor: Color {
        guard !isChecked else {
            return Color(hex: priority == .none ? "34C759" : priority.color) ?? .accentColor
        }
        return Color.primary.opacity(0.28)
    }

    private func handleTap() {
        // Quick bounce before the state flips
        bounceScale = 1.28
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            bounceScale = 1.0
        }
        // Toggle the binding synchronously inside withAnimation so SwiftUI
        // re-renders the checkbox visual within this animation transaction.
        withAnimation { isChecked.toggle() }
        // Side-effects (save, completedAt, etc.) run after the toggle commits.
        onToggle?()
    }
}

#Preview {
    HStack(spacing: 20) {
        CheckboxButton(isChecked: .constant(false))
        CheckboxButton(isChecked: .constant(true))
        CheckboxButton(isChecked: .constant(true), priority: .high)
        CheckboxButton(isChecked: .constant(true), priority: .medium)
    }
    .padding(24)
}
