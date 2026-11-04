import SwiftUI

/// Circular progress ring used in the panel header.
///
/// Animates its fill with a spring whenever `progress` changes.
struct ProgressRing: View {

    /// 0.0 – 1.0. Values outside this range are clamped.
    let progress: Double
    var size: CGFloat       = 52
    var lineWidth: CGFloat  = 5

    var body: some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.primary.opacity(0.10), lineWidth: lineWidth)

            // Filled arc
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(progress, 1))))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [.blue, .indigo]),
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)

            // Percentage label
            VStack(spacing: -1) {
                Text("\(Int(max(0, min(progress, 1)) * 100))")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("%")
                    .font(.system(size: size * 0.15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

#Preview {
    HStack(spacing: 24) {
        ProgressRing(progress: 0)
        ProgressRing(progress: 0.45)
        ProgressRing(progress: 1)
    }
    .padding(24)
}
