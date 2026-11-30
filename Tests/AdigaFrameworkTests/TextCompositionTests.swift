import AdigaFoundation
import AdigaFramework
import AdigaGraphics
import AdigaPlatform
import AdigaTesting
import Testing

/// Composition from an input method in a `TextField` (E12-S4, E16-S1-T8): composing text is held beside the value until it
/// is committed, and committed text is inserted at the caret.
@Suite @MainActor struct TextCompositionTests {
    private func makeField(text: String, caret: Int) throws -> (WidgetTester, TextEditingController, FocusNode) {
        let controller = TextEditingController(text: text)
        controller.value = TextEditingValue(text: text, caret: caret)
        let focus = FocusNode()
        let tester = WidgetTester(
            TextField(controller: controller, focusNode: focus, style: TextStyle(fontSize: 16)),
            width: 240, height: 60)
        focus.requestFocus()
        tester.pump()
        return (tester, controller, focus)
    }

    @Test func composingTextIsHeldUntilItIsCommitted() throws {
        let (tester, controller, _) = try makeField(text: "ab", caret: 2)
        let manager = try #require(tester.runtime.pipelineOwner.focusManager)

        #expect(manager.handleComposition("ni"))
        #expect(controller.composition == "ni")
        #expect(controller.text == "ab")  // the composition is not part of the value yet
        tester.pump()

        // The input method commits the text: the composition ends and the committed text is typed at the caret.
        manager.handleComposition(nil)
        #expect(controller.composition == nil)
        #expect(manager.handleKey(KeyEvent(key: "", isDown: true, characters: "你")))
        #expect(controller.text == "ab你")
    }

    @Test func anEmptyCompositionEndsIt() throws {
        let (tester, controller, _) = try makeField(text: "", caret: 0)
        let manager = try #require(tester.runtime.pipelineOwner.focusManager)
        manager.handleComposition("に")
        #expect(controller.composition == "に")
        manager.handleComposition("")
        #expect(controller.composition == nil)
    }

    @Test func compositionIsIgnoredWithoutAFocusedField() throws {
        let controller = TextEditingController(text: "")
        let tester = WidgetTester(
            TextField(controller: controller, focusNode: FocusNode(), style: TextStyle(fontSize: 16)),
            width: 240, height: 60)
        tester.pump()
        let manager = try #require(tester.runtime.pipelineOwner.focusManager)
        #expect(manager.handleComposition("に") == false)
        #expect(controller.composition == nil)
    }

    /// The caret rectangle for the input method follows the caret, and is only set while the field has focus.
    @Test func theCaretRectangleFollowsTheCaret() throws {
        let (tester, _, _) = try makeField(text: "ab", caret: 2)
        let owner = tester.runtime.pipelineOwner
        let first = try #require(owner.textInputRect)
        #expect(first.height > 0)

        let manager = try #require(owner.focusManager)
        manager.handleKey(KeyEvent(key: "", isDown: true, characters: "c"))
        tester.pump()
        let second = try #require(owner.textInputRect)
        #expect(second.left > first.left)
    }
}
