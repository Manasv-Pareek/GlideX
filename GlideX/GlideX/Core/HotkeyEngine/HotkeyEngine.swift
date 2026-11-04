import AppKit
import CoreGraphics
import OSLog

// MARK: - Delegate

/// Receives hotkey notifications — always called on the main thread.
protocol HotkeyEngineDelegate: AnyObject {
    func hotkeyEngineDidTrigger(_ engine: HotkeyEngine)
}

// MARK: - Engine

/// Listens for the user's global keyboard shortcut system-wide and fires a delegate callback.
///
/// **Why CGEventTap (not NSEvent global monitors):**
/// `NSEvent.addGlobalMonitorForEvents(matching: .keyDown)` is unreliable for background
/// accessory apps and doesn't let you consume the event. CGEventTap at `.cgSessionEventTap`
/// sees all key events before the frontmost app, lets us return `nil` to consume the event,
/// and uses the same Accessibility permission that `GestureEngine` already holds.
///
/// **Suspend/resume during key recording:**
/// When the user is actively typing a new shortcut in `ShortcutsSettingsView`, we suspend the
/// engine so the existing hotkey doesn't fire and swallow the event before the recorder sees it.
final class HotkeyEngine {

    // MARK: - Singleton

    static let shared = HotkeyEngine()
    private init() {}

    // MARK: - Public API

    weak var delegate: HotkeyEngineDelegate?

    /// The currently active shortcut.  Update via `updateConfiguration(_:)`.
    private(set) var configuration: HotkeyConfiguration = .default

    var isRunning: Bool { eventTap != nil }

    /// Installs the CGEventTap.  Call only after `AXIsProcessTrusted()` returns `true`.
    func start() {
        guard !isRunning else { return }
        guard AXIsProcessTrusted() else {
            log.warning("start() called before Accessibility was granted — aborting")
            return
        }
        configuration = .current()
        installTap()
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
        }
        eventTap      = nil
        runLoopSource = nil
        log.info("HotkeyEngine stopped")
    }

    /// Applies a new hotkey configuration, persists it, and re-arms the tap.
    func updateConfiguration(_ config: HotkeyConfiguration) {
        configuration = config
        config.save()
        log.info("Hotkey updated → \(config.displayString, privacy: .public)")
    }

    /// Prevents the tap from firing while the key recorder is active.
    func suspend() {
        isSuspended = true
        log.debug("HotkeyEngine suspended (key recorder active)")
    }

    /// Re-arms the tap after key recording is finished.
    func resume() {
        isSuspended = false
        log.debug("HotkeyEngine resumed")
    }

    // MARK: - Private State

    private var eventTap:      CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var isSuspended    = false
    private let log            = Logger(subsystem: "com.glide.app", category: "HotkeyEngine")

    // MARK: - Tap Installation

    private func installTap() {
        let mask: CGEventMask = 1 << CGEventType.keyDown.rawValue
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap:              .cgSessionEventTap,
            place:            .headInsertEventTap,
            options:          .defaultTap,
            eventsOfInterest: mask,
            callback:         HotkeyEngine.tapCallback,
            userInfo:         selfPtr
        ) else {
            log.error("CGEventTapCreate failed — Accessibility permission required")
            return
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap      = tap
        self.runLoopSource = source
        log.info("HotkeyEngine tap installed ✓  shortcut=\(self.configuration.displayString, privacy: .public)")
    }

    // MARK: - C-Compatible Static Callback

    private static let tapCallback: CGEventTapCallBack = { _, type, event, refcon in
        guard let refcon else { return Unmanaged.passUnretained(event) }
        let engine = Unmanaged<HotkeyEngine>.fromOpaque(refcon).takeUnretainedValue()
        return engine.handle(type: type, event: event)
    }

    // MARK: - Event Handling

    @discardableResult
    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // Re-enable if the system disabled the tap.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            log.warning("Event tap was disabled by system — re-enabled")
            return nil
        }

        guard type == .keyDown, !isSuspended else {
            return Unmanaged.passUnretained(event)
        }

        let eventKeyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        guard eventKeyCode == configuration.keyCode else {
            return Unmanaged.passUnretained(event)
        }

        // Compare only the four modifier keys; strip Caps Lock and others.
        let relevant: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
        let eventMods  = CGEventFlags(rawValue: event.flags.rawValue).intersection(relevant)
        let targetMods = nsMods(configuration.modifiers).intersection(relevant)

        guard eventMods == targetMods else {
            return Unmanaged.passUnretained(event)
        }

        log.info("Global hotkey triggered ✓  (\(self.configuration.displayString, privacy: .public))")

        // Consume the event — don't let it reach the frontmost app.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.hotkeyEngineDidTrigger(self)
        }
        return nil
    }

    // MARK: - Helpers

    private func nsMods(_ mods: NSEvent.ModifierFlags) -> CGEventFlags {
        var flags = CGEventFlags()
        if mods.contains(.control) { flags.insert(.maskControl) }
        if mods.contains(.option)  { flags.insert(.maskAlternate) }
        if mods.contains(.shift)   { flags.insert(.maskShift) }
        if mods.contains(.command) { flags.insert(.maskCommand) }
        return flags
    }
}
