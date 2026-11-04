import SwiftUI
import AppKit
import Carbon.HIToolbox

// MARK: - Key Recorder NSView

/// A bare `NSView` that enters a "recording" state on click, captures the next
/// key+modifier combo, and calls `onRecord` with the result.
///
/// Communicates suspend/resume to `HotkeyEngine` so the existing shortcut doesn't
/// fire and consume the key press while the user is typing a new one.
private final class KeyRecorderNSView: NSView {

    var onRecord: ((HotkeyConfiguration) -> Void)?
    var config: HotkeyConfiguration = .default { didSet { needsDisplay = true } }

    private var isRecording = false {
        didSet { needsDisplay = true }
    }

    // MARK: - First Responder

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        guard !isRecording else { return }
        window?.makeFirstResponder(self)
        isRecording = true
        HotkeyEngine.shared.suspend()   // prevent existing shortcut from firing
    }

    override func resignFirstResponder() -> Bool {
        if isRecording {
            isRecording = false
            HotkeyEngine.shared.resume()
        }
        return super.resignFirstResponder()
    }

    // MARK: - Key Capture

    override func keyDown(with event: NSEvent) {
        guard isRecording else { super.keyDown(with: event); return }

        // Esc cancels without saving
        if event.keyCode == UInt16(kVK_Escape) {
            isRecording = false
            HotkeyEngine.shared.resume()
            return
        }

        // Require at least one modifier to avoid hijacking bare letter keys
        let mods = event.modifierFlags.intersection([.control, .option, .shift, .command])
        guard !mods.isEmpty else {
            NSSound.beep()
            return
        }

        let newConfig = HotkeyConfiguration(keyCode: event.keyCode, modifiers: mods)
        isRecording = false
        HotkeyEngine.shared.resume()
        onRecord?(newConfig)
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        let rect   = bounds.insetBy(dx: 1, dy: 1)
        let radius: CGFloat = 6
        let path   = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        if isRecording {
            NSColor.controlAccentColor.withAlphaComponent(0.12).setFill()
            path.fill()
            path.lineWidth = 1.5
            NSColor.controlAccentColor.setStroke()
        } else {
            NSColor.controlBackgroundColor.setFill()
            path.fill()
            path.lineWidth = 1
            NSColor.separatorColor.setStroke()
        }
        path.stroke()

        let label: String = isRecording ? "Type a shortcut…" : config.displayString
        let color: NSColor = isRecording ? .controlAccentColor : .labelColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font:            NSFont.monospacedSystemFont(ofSize: 13, weight: .medium),
            .foregroundColor: color
        ]
        let labelSize   = label.size(withAttributes: attrs)
        let labelOrigin = NSPoint(
            x: (bounds.width  - labelSize.width)  / 2,
            y: (bounds.height - labelSize.height) / 2
        )
        label.draw(at: labelOrigin, withAttributes: attrs)
    }
}

// MARK: - SwiftUI Representable

private struct KeyRecorderView: NSViewRepresentable {
    @Binding var configuration: HotkeyConfiguration

    func makeNSView(context: Context) -> KeyRecorderNSView {
        let view       = KeyRecorderNSView()
        view.config    = configuration
        view.onRecord  = { [weak view] newConfig in
            configuration = newConfig
            view?.config  = newConfig
        }
        return view
    }

    func updateNSView(_ nsView: KeyRecorderNSView, context: Context) {
        nsView.config = configuration
    }
}

// MARK: - Shortcuts Settings View

/// "Shortcuts" tab in Glide's Settings window.
///
/// Surfaces two input alternatives for users who don't use their trackpad:
///
/// 1. **Global Keyboard Shortcut** — user-configurable, recorded inline with a
///    single click. Default: ⌃⇧Space.
/// 2. **Mouse Edge Hover** — move the cursor to the left screen edge and hold
///    briefly to open the panel. On by default.
struct ShortcutsSettingsView: View {

    @State private var hotkeyConfig:     HotkeyConfiguration = .current()
    @State private var mouseEdgeEnabled: Bool                 = MouseEdgeMonitor.isStoredEnabled()

    var body: some View {
        Form {

            // ── Global Keyboard Shortcut ─────────────────────────────────────
            Section {
                HStack(spacing: 10) {
                    Text("Toggle Panel")

                    Spacer()

                    KeyRecorderView(configuration: $hotkeyConfig)
                        .frame(width: 160, height: 28)
                        .onChange(of: hotkeyConfig) { _, newConfig in
                            HotkeyEngine.shared.updateConfiguration(newConfig)
                        }

                    Button("Reset") {
                        hotkeyConfig = .default
                        HotkeyEngine.shared.updateConfiguration(.default)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Reset to default shortcut (⌃⇧Space)")
                }

                Text("Click the shortcut field, then press your preferred key combination. At least one modifier key (⌃ ⌥ ⇧ ⌘) is required. Press Esc to cancel recording.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Global Keyboard Shortcut")
            } footer: {
                Text("Works system-wide — opens the panel even when another app is in the foreground.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }

            // ── Mouse Edge Hover ─────────────────────────────────────────────
            Section {
                Toggle(isOn: $mouseEdgeEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Open panel on left screen edge hover")
                        Text("Move your cursor to the far-left edge and hold it there briefly.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }
                .onChange(of: mouseEdgeEnabled) { _, enabled in
                    if enabled { MouseEdgeMonitor.shared.enable() }
                    else       { MouseEdgeMonitor.shared.disable() }
                }
            } header: {
                Text("Mouse Edge Hover")
            } footer: {
                Text("Ideal for external mouse users. Hover delay is 0.35 s to avoid accidental triggers.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 360)
        .onAppear {
            hotkeyConfig     = .current()
            mouseEdgeEnabled = MouseEdgeMonitor.isStoredEnabled()
        }
    }
}

#Preview {
    ShortcutsSettingsView()
}
