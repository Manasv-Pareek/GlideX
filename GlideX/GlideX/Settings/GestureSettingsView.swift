import SwiftUI

/// Gesture tab: sensitivity preset picker with live preview description.
///
/// Changes are applied to `GestureEngine.shared.configuration` immediately —
/// no restart required.
struct GestureSettingsView: View {

    @State private var preset: SensitivityPreset = SensitivityPreset.current()

    var body: some View {
        Form {
            Section {
                Picker("Sensitivity", selection: $preset) {
                    ForEach(SensitivityPreset.allCases) { p in
                        Text(p.label).tag(p)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: preset) { _, newPreset in
                    UserDefaults.standard.set(newPreset.rawValue, forKey: "glide.gestureSensitivity")
                    // Apply live — no need to restart the engine
                    GestureEngine.shared.configuration = newPreset.configuration
                }

                Text(preset.settingsDescription)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .animation(.easeInOut(duration: 0.2), value: preset)
            } header: {
                Text("Left-edge swipe sensitivity")
            } footer: {
                Text("Adjust if the panel opens accidentally while scrolling, or doesn't respond quickly enough.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            Section("Advanced") {
                // Read-only display of the active raw values
                LabeledContent("Edge zone",       value: formattedPt(preset.configuration.edgeThreshold))
                LabeledContent("Minimum swipe",   value: formattedPt(preset.configuration.minimumDelta))
                LabeledContent("Minimum velocity", value: "\(Int(preset.configuration.minimumVelocity)) pt/s")
                LabeledContent("Cooldown",         value: "\(String(format: "%.1f", preset.configuration.cooldownInterval)) s")
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 310)
        .onAppear { preset = SensitivityPreset.current() }
    }

    private func formattedPt(_ value: CGFloat) -> String { "\(Int(value)) pt" }
}

#Preview {
    GestureSettingsView()
}
