import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import Testing

@testable import AdigaFramework

/// Multi-line text fields and the input-method guard (core widget plan, Phase 4: P4-5 and P4-3).
@MainActor
@Suite("Multi-line text (P4-5) and input methods (P4-3)")
struct MultilineTextFieldTests {
    /// 14 points: a glyph is 7.7 wide and a line 16.8 tall. 46.2 points fits six glyphs.
    private let style = TextStyle(fontSize: 14, color: Color(value: 0xFF00_0000))
    private let engine = ApproximateTextLayout()
    private let wrap = 46.2
    private var line: Double { engine.lineHeight(style) }

    @Test func aCaretAfterAWrapSitsAtTheStartOfTheNextLine() {
        // "aaaa bbbb": the second word does not fit on the first line, so it starts line 1.
        let start = engine.caretPosition("aaaa bbbb", style: style, maxWidth: wrap, utf16Offset: 5)
        #expect(start.dx == 0)
        #expect(abs(start.dy - line) < 0.0001)

        let before = engine.caretPosition("aaaa bbbb", style: style, maxWidth: wrap, utf16Offset: 4)
        #expect(abs(before.dx - 4 * 7.7) < 0.0001)
        #expect(before.dy == 0)
    }

    @Test func aLineBreakStartsANewLine() {
        let caret = engine.caretPosition("ab\ncd", style: style, maxWidth: 500, utf16Offset: 3)
        #expect(caret.dx == 0)
        #expect(abs(caret.dy - line) < 0.0001)
    }

    @Test func aPointPicksTheLineAndTheNearestBoundary() {
        let offset = engine.utf16Offset(
            "aaaa bbbb", style: style, maxWidth: wrap, at: Offset(dx: 0.4, dy: line + 1))
        #expect(offset == 5)
    }

    @Test func enterStartsALineOnlyInMultiLineText() {
        let single = TextEditingController(text: "ab")
        single.value = TextEditingValue(text: "ab", caret: 2)
        _ = TextEditingKeys.apply(
            KeyEvent(key: "Enter", isDown: true, characters: "\n"), to: single, shiftHeld: false,
            commandOrControlHeld: false)
        #expect(single.value.text == "ab")

        let multi = TextEditingController(text: "ab")
        multi.value = TextEditingValue(text: "ab", caret: 2)
        let used = TextEditingKeys.apply(
            KeyEvent(key: "Enter", isDown: true, characters: "\n"), to: multi, shiftHeld: false,
            commandOrControlHeld: false, multiline: true)
        #expect(used)
        #expect(multi.value.text == "ab\n")
    }

    @Test func upAndDownAreUsedOnlyWhenTheFieldMovesLines() {
        let controller = TextEditingController(text: "ab")
        let moved = TextEditingKeys.apply(
            KeyEvent(key: "ArrowDown", isDown: true, characters: nil), to: controller, shiftHeld: false,
            commandOrControlHeld: false)
        #expect(!moved)
    }

    @Test func aComposingInputMethodOwnsTheKeys() {
        let controller = TextEditingController(text: "ab")
        controller.value = TextEditingValue(text: "ab", caret: 2)
        controller.composition = "k"
        let used = TextEditingKeys.apply(
            KeyEvent(key: "Backspace", isDown: true, characters: nil), to: controller, shiftHeld: false,
            commandOrControlHeld: false, multiline: true)
        #expect(!used)
        #expect(controller.value.text == "ab")
    }

    @Test func aMultiLineFieldGrowsThenScrollsToKeepTheCaretInView() {
        let controller = TextEditingController(text: "aaaa bbbb cccc")
        controller.value = TextEditingValue(text: "aaaa bbbb cccc", caret: 14)
        let field = RenderEditable(value: controller.value, style: style, focused: true)
        field.controller = controller
        field.multiline = true
        let owner = PipelineOwner()
        owner.setRootNode(field)
        owner.setRootConstraints(BoxConstraints(maxWidth: wrap, maxHeight: 40))
        owner.flushLayout()

        // Three lines are 50.4 tall, which is clamped to the 40 points the box allows, so the text scrolls.
        #expect(field.size.height == 40)
        #expect(abs(field.scrollY - (3 * line - 40)) < 0.0001)
        _ = owner
    }

    @Test func upAndDownMoveTheCaretBetweenLinesKeepingTheColumn() {
        let controller = TextEditingController(text: "aaaa bbbb cccc")
        controller.value = TextEditingValue(text: "aaaa bbbb cccc", caret: 2)
        let field = RenderEditable(value: controller.value, style: style, focused: true)
        field.controller = controller
        field.multiline = true
        let owner = PipelineOwner()
        owner.setRootNode(field)
        owner.setRootConstraints(BoxConstraints(maxWidth: wrap, maxHeight: 100))
        owner.flushLayout()

        // Caret at column 2 of line 0. Down goes to column 2 of line 1, which is offset 5 + 2.
        #expect(controller.verticalMove?(1) == true)
        #expect(controller.value.extent == 7)
        _ = owner
    }

    @Test func aSelectionAcrossLinesIsDrawnLineByLine() {
        let rects = RenderEditable.selectionRects(
            from: Offset(dx: 10, dy: 0), to: Offset(dx: 20, dy: 2 * line), lineHeight: line, width: 100)
        #expect(rects.count == 3)
        #expect(rects[0] == Rect.fromLTWH(10, 0, 90, line))
        #expect(rects[1] == Rect.fromLTWH(0, line, 100, line))
        #expect(rects[2] == Rect.fromLTWH(0, 2 * line, 20, line))
    }
}
