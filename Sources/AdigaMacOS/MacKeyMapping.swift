/// Maps macOS virtual key codes (`NSEvent.keyCode`, the Carbon `kVK_*` values) to the key names used by `KeyEvent`.
///
/// This file has no AppKit import, so the table is testable on every platform.
/// Printable keys are not in the table: the embedder sends `charactersIgnoringModifiers` for them.
public enum MacKeyMapping {
    /// Named keys and modifier keys. Left and right modifiers share a name.
    static let names: [UInt16: String] = [
        0x24: "Enter",
        0x30: "Tab",
        0x31: "Space",
        0x33: "Backspace",
        0x35: "Escape",
        0x73: "Home",
        0x74: "PageUp",
        0x75: "Delete",
        0x77: "End",
        0x79: "PageDown",
        0x7B: "ArrowLeft",
        0x7C: "ArrowRight",
        0x7D: "ArrowDown",
        0x7E: "ArrowUp",
        0x37: "Command",
        0x36: "Command",
        0x38: "Shift",
        0x3C: "Shift",
        0x39: "CapsLock",
        0x3A: "Option",
        0x3D: "Option",
        0x3B: "Control",
        0x3E: "Control",
        0x3F: "Function",
    ]

    /// The name for a key code that is a named key or a modifier, or `nil` for a printable key.
    public static func name(forKeyCode keyCode: UInt16) -> String? {
        names[keyCode]
    }

    /// True when the key code is a modifier key. Modifier keys arrive as `flagsChanged`, not as key down or up.
    public static func isModifier(keyCode: UInt16) -> Bool {
        switch keyCode {
        case 0x37, 0x36, 0x38, 0x3C, 0x39, 0x3A, 0x3D, 0x3B, 0x3E, 0x3F:
            return true
        default:
            return false
        }
    }
}
