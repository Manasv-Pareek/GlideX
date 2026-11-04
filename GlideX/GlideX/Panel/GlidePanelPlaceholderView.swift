import SwiftUI

/// Temporary SwiftUI content hosted inside GlidePanel for Phase 3.
/// Replaced by the full task list UI in Phase 5 (GlidePanelView).
struct GlidePanelPlaceholderView: View {

    @State private var appeared = false

    var body: some View {
        ZStack {
            // Frosted-glass panel background — inherits the system accent
            // colour and blurs whatever is behind the panel.
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                // Branding
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 52, weight: .medium))
                    .foregroundStyle(.blue)
                    .scaleEffect(appeared ? 1 : 0.6)
                    .opacity(appeared ? 1 : 0)

                Text("Glide")
                    .font(.title.bold())
                    .opacity(appeared ? 1 : 0)

                VStack(spacing: 6) {
                    Text("Panel shell — Phase 3 ✓")
                        .font(.callout.bold())
                        .foregroundStyle(.primary)

                    Text("Full task UI arrives in Phase 5")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .opacity(appeared ? 1 : 0)

                Divider()
                    .padding(.horizontal, 32)
                    .opacity(appeared ? 1 : 0)

                // Dismiss hint
                HStack(spacing: 6) {
                    Image(systemName: "escape")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Text("Press Esc or click outside to dismiss")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .opacity(appeared ? 1 : 0)
            }
            .padding(32)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.05)) {
                appeared = true
            }
        }
        .onDisappear {
            appeared = false
        }
    }
}

#Preview {
    GlidePanelPlaceholderView()
        .frame(width: GlidePanel.width, height: 680)
}
