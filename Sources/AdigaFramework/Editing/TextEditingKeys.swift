import AdigaPlatform

/// Maps key events to edits of a single-line field (E12-S4). Keys that do not edit the text return false, so Tab
/// still moves focus and shortcuts still run. Typed text comes from `KeyEvent.characters`, so Shift and keyboard
/// layouts apply. Command or Control with A, C, X or V selects all, copies, cuts or pastes. Other Command or Control
/// combinations are left to shortcuts.
enum TextEditingKeys {
    /// Applies `event` to `controller`. Returns true when the key edited, moved within the text, or was a clipboard
    /// or select-all command. In `multiline` text, Enter inserts a line break, and Up and Down move between lines (through
    /// `controller.verticalMove`). While an input method is composing, the keys are left to it: nothing is edited and the
    /// key is not used.
    @MainActor
    static func apply(
        _ event: KeyEvent, to controller: TextEditingController, shiftHeld: Bool, commandOrControlHeld: Bool,
        clipboard: (any Clipboard)? = nil, multiline: Bool = false
    ) -> Bool {
        guard event.isDown else { return false }
        if let composing = controller.composition, !composing.isEmpty {
            return false
        }
        var value = controller.value
        if commandOrControlHeld {
            switch event.key.lowercased() {
            case "a":
                value.selectAll()
            case "c":
                guard let clipboard, !value.isCollapsed else { return false }
                clipboard.setString(String(value.text[selectedRange(of: value)]))
                return true
            case "x":
                guard let clipboard, !value.isCollapsed else { return false }
                clipboard.setString(String(value.text[selectedRange(of: value)]))
                value.deleteBackward()
            case "v":
                guard let clipboard, let pasted = clipboard.string(), !pasted.isEmpty else { return false }
                value.insert(pasted)
            default:
                return false
            }
            controller.value = value
            return true
        }
        switch event.key {
        case "Enter", "Return":
            guard multiline else { return false }
            value.insert("\n")
        case "ArrowUp", "ArrowDown":
            guard let move = controller.verticalMove else { return false }
            return move(event.key == "ArrowUp" ? -1 : 1)
        case "Backspace":
            value.deleteBackward()
        case "Delete":
            value.deleteForward()
        case "ArrowLeft":
            value.moveCaret(by: -1, extendSelection: shiftHeld)
        case "ArrowRight":
            value.moveCaret(by: 1, extendSelection: shiftHeld)
        case "Home":
            value.moveToStart(extendSelection: shiftHeld)
        case "End":
            value.moveToEnd(extendSelection: shiftHeld)
        default:
            guard let typed = event.characters, !typed.isEmpty, typed.unicodeScalars.allSatisfy(isPrintable) else {
                return false
            }
            value.insert(typed)
        }
        controller.value = value
        return true
    }

    /// The text range for the selection, as indices into `value.text`.
    private static func selectedRange(of value: TextEditingValue) -> Range<String.Index> {
        let selection = value.selection
        let start = value.text.index(value.text.startIndex, offsetBy: selection.lowerBound)
        let end = value.text.index(value.text.startIndex, offsetBy: selection.upperBound)
        return start..<end
    }

    /// Printable text: not a control character, and not in the private-use range where macOS puts arrow and
    /// function keys.
    static func isPrintable(_ scalar: Unicode.Scalar) -> Bool {
        let value = scalar.value
        if value < 0x20 || value == 0x7F { return false }
        if (0xE000...0xF8FF).contains(value) { return false }
        return true
    }
}
