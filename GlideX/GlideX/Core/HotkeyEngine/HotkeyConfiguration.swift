import AppKit
import Carbon.HIToolbox

/// Describes the global keyboard shortcut that toggles the Glide panel.
///
/// Persisted in `UserDefaults` so the user's chosen shortcut survives app restarts.
struct HotkeyConfiguration: Equatable {

    // MARK: - Properties

    /// Virtual key code — matches `CGEventField.keyboardEventKeycode` values.
    var keyCode: UInt16

    /// Required modifier flags (only .command, .option, .control, .shift are considered).
    var modifiers: NSEvent.ModifierFlags

    // MARK: - Defaults

    /// Default shortcut: ⌃⇧Space.
    /// Chosen because it doesn't conflict with common system or app shortcuts.
    static let `default` = HotkeyConfiguration(
        keyCode: UInt16(kVK_Space),
        modifiers: [.control, .shift]
    )

    // MARK: - Persistence

    private static let keyCodeKey   = "glide.hotkey.keyCode"
    private static let modifiersKey = "glide.hotkey.modifiers"

    /// Loads the user's saved shortcut from UserDefaults, falling back to `.default`.
    static func current() -> HotkeyConfiguration {
        let ud = UserDefaults.standard
        guard ud.object(forKey: keyCodeKey) != nil else { return .default }
        let code    = UInt16(ud.integer(forKey: keyCodeKey))
        let rawMods = UInt(bitPattern: ud.integer(forKey: modifiersKey))
        return HotkeyConfiguration(keyCode: code,
                                   modifiers: NSEvent.ModifierFlags(rawValue: rawMods))
    }

    /// Persists this configuration to UserDefaults.
    func save() {
        UserDefaults.standard.set(Int(keyCode),           forKey: Self.keyCodeKey)
        UserDefaults.standard.set(Int(modifiers.rawValue), forKey: Self.modifiersKey)
    }

    // MARK: - Display

    /// Human-readable string, e.g. "⌃⇧Space" or "⌥⌘G".
    var displayString: String { modifierString + keyString }

    var modifierString: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option)  { s += "⌥" }
        if modifiers.contains(.shift)   { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s
    }

    var keyString: String {
        switch Int(keyCode) {
        case kVK_Space:        return "Space"
        case kVK_Return:       return "Return"
        case kVK_Tab:          return "Tab"
        case kVK_Escape:       return "Esc"
        case kVK_Delete:       return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_UpArrow:      return "↑"
        case kVK_DownArrow:    return "↓"
        case kVK_LeftArrow:    return "←"
        case kVK_RightArrow:   return "→"
        case kVK_F1:           return "F1"
        case kVK_F2:           return "F2"
        case kVK_F3:           return "F3"
        case kVK_F4:           return "F4"
        case kVK_F5:           return "F5"
        case kVK_F6:           return "F6"
        case kVK_F7:           return "F7"
        case kVK_F8:           return "F8"
        case kVK_F9:           return "F9"
        case kVK_F10:          return "F10"
        case kVK_F11:          return "F11"
        case kVK_F12:          return "F12"
        default:               return keyCharacterFromLayout(for: keyCode).uppercased()
        }
    }

    // MARK: - Layout Translation

    /// Uses the current keyboard layout (TIS) to translate a virtual key code
    /// into its printable character — so the display adapts to AZERTY, Dvorak, etc.
    private func keyCharacterFromLayout(for keyCode: UInt16) -> String {
        guard
            let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
            let ptr    = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return "?" }

        let cfData = Unmanaged<CFData>.fromOpaque(ptr).takeUnretainedValue() as Data
        return cfData.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) -> String in
            guard let base = bytes.baseAddress else { return "?" }
            let layout = base.assumingMemoryBound(to: UCKeyboardLayout.self)
            var deadKeyState: UInt32 = 0
            var chars = [UniChar](repeating: 0, count: 4)
            var length = 0
            let status = UCKeyTranslate(
                layout, keyCode,
                UInt16(kUCKeyActionDisplay), 0,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState, 4, &length, &chars
            )
            guard status == noErr, length > 0 else { return "?" }
            return String(chars[0 ..< length].map { Character(Unicode.Scalar($0)!) })
        }
    }
}
