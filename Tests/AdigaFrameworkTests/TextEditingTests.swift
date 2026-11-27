import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class EditingSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

private func typed(_ text: String) -> KeyEvent {
    KeyEvent(key: text, isDown: true, characters: text)
}

@Suite struct TextEditingValueTests {
    @Test func caretStartsAtTheEndAndTypingInsertsThere() {
        var value = TextEditingValue(text: "ab")
        #expect(value.isCollapsed)
        #expect(value.selection == 2..<2)
        value.insert("c")
        #expect(value.text == "abc")
        #expect(value.selection == 3..<3)
    }

    @Test func insertReplacesTheSelection() {
        var value = TextEditingValue(text: "hello world")
        value.moveToStart(extendSelection: false)
        value.moveCaret(by: 5, extendSelection: true)
        value.insert("bye")
        #expect(value.text == "bye world")
        #expect(value.isCollapsed)
        #expect(value.selection == 3..<3)
    }

    @Test func backspaceDeletesBeforeTheCaretAndIsANoOpAtTheStart() {
        var value = TextEditingValue(text: "abc", caret: 2)
        value.deleteBackward()
        #expect(value.text == "ac")
        #expect(value.selection == 1..<1)
        value.moveToStart(extendSelection: false)
        value.deleteBackward()
        #expect(value.text == "ac")
    }

    @Test func deleteRemovesAfterTheCaretAndIsANoOpAtTheEnd() {
        var value = TextEditingValue(text: "abc", caret: 1)
        value.deleteForward()
        #expect(value.text == "ac")
        #expect(value.selection == 1..<1)
        value.moveToEnd(extendSelection: false)
        value.deleteForward()
        #expect(value.text == "ac")
    }

    @Test func aSelectionDeletesWithEitherKey() {
        var value = TextEditingValue(text: "abcd")
        value.moveCaret(by: -2, extendSelection: false)
        value.moveCaret(by: -1, extendSelection: true)
        // The selection is "b" (the caret moved from 2 to 1 with the anchor at 2), so deleting it leaves "acd".
        value.deleteForward()
        #expect(value.text == "acd")
    }

    @Test func movingWithoutShiftCollapsesASelectionToItsEdge() {
        var value = TextEditingValue(text: "abcd", caret: 1)
        value.moveCaret(by: 2, extendSelection: true)
        #expect(value.selection == 1..<3)
        value.moveCaret(by: -1, extendSelection: false)
        #expect(value.isCollapsed)
        #expect(value.selection == 1..<1)
    }

    @Test func movingRightWithoutShiftGoesToTheEndOfTheSelection() {
        var value = TextEditingValue(text: "abcd", caret: 0)
        value.moveCaret(by: 3, extendSelection: true)
        value.moveCaret(by: 1, extendSelection: false)
        #expect(value.selection == 3..<3)
    }

    @Test func caretStopsAtTheEnds() {
        var value = TextEditingValue(text: "ab", caret: 0)
        value.moveCaret(by: -5, extendSelection: false)
        #expect(value.selection == 0..<0)
        value.moveCaret(by: 9, extendSelection: false)
        #expect(value.selection == 2..<2)
    }

    @Test func selectAllThenTypingReplacesEverything() {
        var value = TextEditingValue(text: "old")
        value.selectAll()
        #expect(value.selection == 0..<3)
        value.insert("new")
        #expect(value.text == "new")
    }

    @Test func characterOffsetsCountGraphemesNotScalars() {
        // "e" followed by a combining acute accent is one character.
        var value = TextEditingValue(text: "e\u{301}x", caret: 1)
        value.deleteBackward()
        #expect(value.text == "x")
    }

    @Test func utf16OffsetsMatchTheEngineUnits() {
        // The emoji takes two UTF-16 units, so "b" starts at unit 3 and is character 2.
        let value = TextEditingValue(text: "a\u{1F600}b")
        #expect(value.utf16Offset(ofCharacter: 1) == 1)
        #expect(value.utf16Offset(ofCharacter: 2) == 3)
        #expect(value.characterOffset(utf16: 3) == 2)
    }
}

@Suite @MainActor struct TextEditingKeyTests {
    @Test func typedCharactersInsertAtTheCaret() {
        let controller = TextEditingController(text: "ac")
        controller.value = TextEditingValue(text: "ac", caret: 1)
        let used = TextEditingKeys.apply(typed("b"), to: controller, shiftHeld: false, commandOrControlHeld: false)
        #expect(used)
        #expect(controller.text == "abc")
    }

    @Test func spaceTypesASpace() {
        let controller = TextEditingController(text: "a")
        let event = KeyEvent(key: "Space", isDown: true, characters: " ")
        #expect(TextEditingKeys.apply(event, to: controller, shiftHeld: false, commandOrControlHeld: false))
        #expect(controller.text == "a ")
    }

    @Test func namedKeysEditAndMove() {
        let controller = TextEditingController(text: "abc")
        func press(_ key: String, shift: Bool = false) -> Bool {
            TextEditingKeys.apply(
                KeyEvent(key: key, isDown: true), to: controller, shiftHeld: shift, commandOrControlHeld: false)
        }
        #expect(press("Backspace"))
        #expect(controller.text == "ab")
        #expect(press("ArrowLeft"))
        #expect(controller.value.selection == 1..<1)
        #expect(press("Delete"))
        #expect(controller.text == "a")
        #expect(press("Home"))
        #expect(press("End", shift: true))
        #expect(controller.value.selection == 0..<1)
    }

    @Test func keysThatDoNotEditAreNotUsed() {
        let controller = TextEditingController(text: "abc")
        // Tab moves focus, Command combinations are shortcuts, releases do nothing, and control characters are not text.
        #expect(!TextEditingKeys.apply(KeyEvent(key: "Tab", isDown: true, characters: "\t"), to: controller, shiftHeld: false, commandOrControlHeld: false))
        #expect(!TextEditingKeys.apply(typed("s"), to: controller, shiftHeld: false, commandOrControlHeld: true))
        #expect(!TextEditingKeys.apply(KeyEvent(key: "b", isDown: false, characters: "b"), to: controller, shiftHeld: false, commandOrControlHeld: false))
        #expect(!TextEditingKeys.apply(KeyEvent(key: "Enter", isDown: true, characters: "\r"), to: controller, shiftHeld: false, commandOrControlHeld: false))
        #expect(controller.text == "abc")
    }
}

/// Clipboard that keeps its text in memory.
@MainActor
private final class MemoryClipboard: Clipboard {
    var stored: String?

    func string() -> String? { stored }
    func setString(_ value: String) { stored = value }
}

@Suite @MainActor struct ClipboardKeyTests {
    private func command(_ key: String) -> KeyEvent {
        KeyEvent(key: key, isDown: true, characters: key)
    }

    @Test func commandASelectsAll() {
        let controller = TextEditingController(text: "abc")
        #expect(TextEditingKeys.apply(command("a"), to: controller, shiftHeld: false, commandOrControlHeld: true))
        #expect(controller.value.selection == 0..<3)
    }

    @Test func commandCCopiesTheSelection() {
        let controller = TextEditingController(text: "abcd")
        let clipboard = MemoryClipboard()
        controller.value = TextEditingValue(text: "abcd", caret: 1)
        controller.value.moveCaret(by: 2, extendSelection: true)
        #expect(TextEditingKeys.apply(command("c"), to: controller, shiftHeld: false, commandOrControlHeld: true, clipboard: clipboard))
        #expect(clipboard.stored == "bc")
        #expect(controller.text == "abcd")
    }

    @Test func commandXCutsAndCommandVPastes() {
        let controller = TextEditingController(text: "abcd")
        let clipboard = MemoryClipboard()
        controller.value.selectAll()
        #expect(TextEditingKeys.apply(command("x"), to: controller, shiftHeld: false, commandOrControlHeld: true, clipboard: clipboard))
        #expect(clipboard.stored == "abcd")
        #expect(controller.text == "")
        clipboard.stored = "hi"
        #expect(TextEditingKeys.apply(command("v"), to: controller, shiftHeld: false, commandOrControlHeld: true, clipboard: clipboard))
        #expect(controller.text == "hi")
    }

    @Test func clipboardKeysNeedAClipboardAndAShortcutsStillRun() {
        let controller = TextEditingController(text: "abc")
        controller.value.selectAll()
        #expect(!TextEditingKeys.apply(command("c"), to: controller, shiftHeld: false, commandOrControlHeld: true))
        #expect(!TextEditingKeys.apply(command("s"), to: controller, shiftHeld: false, commandOrControlHeld: true, clipboard: MemoryClipboard()))
        #expect(controller.text == "abc")
    }
}

@Suite @MainActor struct TextFieldTests {
    @Test func typingReachesTheControllerThroughTheFocusedField() {
        let controller = TextEditingController(text: "ab")
        let focus = FocusNode()
        let runtime = runApp(
            TextField(controller: controller, focusNode: focus),
            host: HeadlessPlatform(),
            surface: EditingSurface(width: 200, height: 40),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        focus.requestFocus()
        #expect(runtime.handleKeyEvent(typed("c")))
        #expect(controller.text == "abc")
        #expect(runtime.handleKeyEvent(KeyEvent(key: "Backspace", isDown: true)))
        #expect(controller.text == "ab")
    }

    @Test func aClickPlacesTheCaretWhereItLands() {
        let controller = TextEditingController(text: "abcdef")
        let focus = FocusNode()
        let runtime = runApp(
            TextField(controller: controller, focusNode: focus, style: TextStyle(fontSize: 10)),
            host: HeadlessPlatform(),
            surface: EditingSurface(width: 200, height: 40),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        // Approximate glyphs are 5.5 points wide at 10 points, so x = 16 is between the third and fourth boundary.
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 16, dy: 5)))
        #expect(controller.value.selection == 3..<3)
    }
}
