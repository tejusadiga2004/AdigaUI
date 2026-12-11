/// The keys a shortcut can name. Each case's raw value is the key name the platform hosts report in `KeyEvent.key`,
/// so `KeyboardKey.enter.rawValue == "Enter"`.
///
/// The list is the keys the macOS, Windows and Linux hosts name (Enter, Tab, Space, Backspace, Escape, Delete, the arrows,
/// Home, End, Page Up and Page Down), plus the letters, digits and common punctuation that arrive as typed characters.
/// Function keys (F1 to F12) and Insert are not reported by the hosts yet, so they are not here. Letters are lowercase and
/// match either case.
public enum KeyboardKey: String, CaseIterable, Sendable {
    // Named keys
    case enter = "Enter"
    case tab = "Tab"
    case space = "Space"
    case backspace = "Backspace"
    case escape = "Escape"
    case delete = "Delete"
    case home = "Home"
    case end = "End"
    case pageUp = "PageUp"
    case pageDown = "PageDown"
    case arrowUp = "ArrowUp"
    case arrowDown = "ArrowDown"
    case arrowLeft = "ArrowLeft"
    case arrowRight = "ArrowRight"

    // Letters
    case a = "a"
    case b = "b"
    case c = "c"
    case d = "d"
    case e = "e"
    case f = "f"
    case g = "g"
    case h = "h"
    case i = "i"
    case j = "j"
    case k = "k"
    case l = "l"
    case m = "m"
    case n = "n"
    case o = "o"
    case p = "p"
    case q = "q"
    case r = "r"
    case s = "s"
    case t = "t"
    case u = "u"
    case v = "v"
    case w = "w"
    case x = "x"
    case y = "y"
    case z = "z"

    // Digits (the number row; the keypad types the same characters)
    case zero = "0"
    case one = "1"
    case two = "2"
    case three = "3"
    case four = "4"
    case five = "5"
    case six = "6"
    case seven = "7"
    case eight = "8"
    case nine = "9"

    // Punctuation
    case comma = ","
    case period = "."
    case slash = "/"
    case backslash = "\\"
    case semicolon = ";"
    case quote = "'"
    case minus = "-"
    case equal = "="
    case leftBracket = "["
    case rightBracket = "]"
    case backtick = "`"
}

extension Shortcut {
    /// Creates a shortcut for `key`. `modifiers` use `Shortcut.command`, `Shortcut.shift`, `Shortcut.option` and
    /// `Shortcut.control`.
    public init(key: KeyboardKey, modifiers: Set<String> = [], action: @escaping @MainActor () -> Void) {
        self.init(key: key.rawValue, modifiers: modifiers, action: action)
    }
}
