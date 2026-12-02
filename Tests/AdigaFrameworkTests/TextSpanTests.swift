import AdigaFoundation
import AdigaGraphics
import Testing

/// Rich text spans (core widget plan, Phase 4: P4-6, the model part). Flattening follows Flutter's TextSpan: unset
/// style fields are inherited, and children draw after their parent's text.
@Suite("Text spans (P4-6)")
struct TextSpanTests {
    private let base = TextStyle(fontSize: 14, color: Color(value: 0xFF00_0000))

    @Test func aPlainSpanIsOnePiece() {
        let pieces = TextSpan(text: "Hello").flattened(base: base)
        #expect(pieces == [StyledRun(text: "Hello", style: base)])
    }

    @Test func aChildChangesOnlyTheFieldsItSets() {
        let span = TextSpan(
            text: "a ",
            children: [TextSpan(text: "b", style: TextStyleOverride(color: Color(value: 0xFFFF_0000)))])
        let pieces = span.flattened(base: base)

        #expect(pieces.count == 2)
        #expect(pieces[1].text == "b")
        #expect(pieces[1].style.color == Color(value: 0xFFFF_0000))
        // The size and the rest of the style are inherited from the root.
        #expect(pieces[1].style.fontSize == 14)
    }

    @Test func overridesNestAndInheritFromTheirParent() {
        let span = TextSpan(
            style: TextStyleOverride(fontSize: 20),
            children: [
                TextSpan(
                    text: "x",
                    style: TextStyleOverride(italic: true),
                    children: [TextSpan(text: "y", style: TextStyleOverride(color: Color(value: 0xFF00_FF00)))])
            ])
        let pieces = span.flattened(base: base)

        #expect(pieces.map(\.text) == ["x", "y"])
        #expect(pieces[0].style.fontSize == 20 && pieces[0].style.italic)
        #expect(pieces[1].style.fontSize == 20 && pieces[1].style.italic)
        #expect(pieces[1].style.color == Color(value: 0xFF00_FF00))
    }

    @Test func neighboursWithTheSameStyleAreJoined() {
        let span = TextSpan(
            text: "ab",
            children: [TextSpan(text: "cd"), TextSpan(text: "", style: TextStyleOverride(fontSize: 3))])
        let pieces = span.flattened(base: base)

        #expect(pieces == [StyledRun(text: "abcd", style: base)])
    }

    @Test func plainTextIgnoresStyles() {
        let span = TextSpan(text: "a", children: [TextSpan(text: "b", style: TextStyleOverride(fontSize: 9))])
        #expect(span.plainText == "ab")
    }
}
