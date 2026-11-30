// Text input for the Win32 embedder (E16-S1-T5). Windows sends typed characters as WM_CHAR messages, as UTF-16 code
// units, after the key down. This file turns those units into text. It holds no window state, so it can be tested.
// Windows only.

#if os(Windows)

/// Joins WM_CHAR code units into text. A character outside the Basic Multilingual Plane arrives as two units, a high
/// surrogate and then a low surrogate, so a high surrogate is kept until its pair arrives.
struct TextInputRules: Sendable {
    private var pendingHighSurrogate: UInt16?

    /// The text for one WM_CHAR unit. Nil when the unit is a control character (Enter, Backspace, Tab, Escape, which
    /// reach the app as named keys), a surrogate still waiting for its pair, or a lone surrogate.
    mutating func text(forCharacterUnit unit: UInt16) -> String? {
        if Self.isHighSurrogate(unit) {
            pendingHighSurrogate = unit
            return nil
        }
        let units: [UInt16]
        if Self.isLowSurrogate(unit) {
            guard let high = pendingHighSurrogate else { return nil }
            units = [high, unit]
        } else {
            units = [unit]
        }
        pendingHighSurrogate = nil
        let text = String(decoding: units, as: UTF16.self)
        guard text.unicodeScalars.allSatisfy(Self.isTypeable) else { return nil }
        return text
    }

    /// Printable characters: not a control character (below 0x20, or the delete character 0x7F).
    static func isTypeable(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value >= 0x20 && scalar.value != 0x7F
    }

    /// Text from a committed input-method string (UTF-16 units). Control characters are dropped. Nil when nothing is left.
    static func text(fromUTF16 units: [UInt16]) -> String? {
        var result = ""
        for scalar in String(decoding: units, as: UTF16.self).unicodeScalars where isTypeable(scalar) {
            result.unicodeScalars.append(scalar)
        }
        return result.isEmpty ? nil : result
    }

    private static func isHighSurrogate(_ unit: UInt16) -> Bool {
        (0xD800...0xDBFF).contains(unit)
    }

    private static func isLowSurrogate(_ unit: UInt16) -> Bool {
        (0xDC00...0xDFFF).contains(unit)
    }
}

#endif
