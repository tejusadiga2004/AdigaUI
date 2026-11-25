// Win32 virtual-key codes for the keys the app receives, named as the macOS embedder names them, so one app sees the
// same names on both platforms. Printable keys are not named here: they arrive as text input, which is not built yet.
// Windows only; the file compiles to nothing elsewhere.

#if os(Windows)
enum Win32KeyMapping {
    /// Named keys and modifiers by virtual-key code. Left and right modifiers share a name. The Alt key is named
    /// "Option" and the Windows key is not named, to match the macOS names.
    static let names: [UInt16: String] = [
        0x08: "Backspace",
        0x09: "Tab",
        0x0D: "Enter",
        0x10: "Shift",
        0x11: "Control",
        0x12: "Option",
        0x14: "CapsLock",
        0x1B: "Escape",
        0x20: "Space",
        0x21: "PageUp",
        0x22: "PageDown",
        0x23: "End",
        0x24: "Home",
        0x25: "ArrowLeft",
        0x26: "ArrowUp",
        0x27: "ArrowRight",
        0x28: "ArrowDown",
        0x2E: "Delete",
        0xA0: "Shift",
        0xA1: "Shift",
        0xA2: "Control",
        0xA3: "Control",
        0xA4: "Option",
        0xA5: "Option",
    ]

    /// The name for a virtual-key code, or nil for a key the app does not receive.
    static func name(forVirtualKey code: UInt16) -> String? {
        names[code]
    }
}
#endif
