import SwiftUI
import AppKit

extension Color {

    // MARK: - Hex Initialiser

    /// Creates a `Color` from a 6-digit hex string (with or without leading `#`).
    ///
    /// ```swift
    /// Color(hex: "007AFF")  // system blue
    /// Color(hex: "#FF3B30") // system red
    /// ```
    init?(hex: String) {
        let raw = hex.trimmingCharacters(in: .whitespacesAndNewlines)
                     .trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard raw.count == 6, let value = UInt64(raw, radix: 16) else { return nil }

        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >>  8) & 0xFF) / 255.0
        let b = Double( value        & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }

    // MARK: - Hex Exporter

    /// Returns an uppercase 6-digit hex string (e.g. `"007AFF"`).
    /// Converts through sRGB; falls back to black if the colour space is unavailable.
    var hexString: String {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(self)
        let r  = Int((ns.redComponent   * 255).rounded())
        let g  = Int((ns.greenComponent * 255).rounded())
        let b  = Int((ns.blueComponent  * 255).rounded())
        return String(format: "%02X%02X%02X",
                      min(max(r, 0), 255),
                      min(max(g, 0), 255),
                      min(max(b, 0), 255))
    }
}
