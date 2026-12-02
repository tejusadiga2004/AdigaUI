import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Rich text through the widget, the render object, the picture and its codec (core widget plan, Phase 4: P4-6).
@MainActor
@Suite("Rich text (P4-6)")
struct RichTextTests {
    private let base = TextStyle(fontSize: 14, color: Color(value: 0xFF00_0000))

    private func drawnRuns(_ box: RenderBox) -> [TextRun] {
        let (owner, picture) = coreFrame(box, BoxConstraints(maxWidth: 300, maxHeight: 100))
        _ = owner
        return (picture?.commands ?? []).compactMap { command -> TextRun? in
            if case .drawText(let run) = command { return run }
            return nil
        }
    }

    @Test func textRichMountsARenderTextWithItsPieces() throws {
        let span = TextSpan(text: "Hello ", children: [TextSpan(text: "world", style: TextStyleOverride(italic: true))])
        let root = mountRoot(Text.rich(span, style: base))
        let box = try #require(coreRenderObject(of: topLeaf(root)) as? RenderText)

        #expect(box.runs.map(\.text) == ["Hello ", "world"])
        #expect(box.runs[1].style.italic)
        #expect(!box.runs[0].style.italic)
        #expect(box.runs[1].style.fontSize == 14)
    }

    @Test func aRichRunIsDrawnWithItsPieces() {
        let span = TextSpan(text: "a", children: [TextSpan(text: "b", style: TextStyleOverride(fontSize: 20))])
        let box = RenderText(text: "ab", style: base, runs: span.flattened(base: base))
        let runs = drawnRuns(box)

        #expect(runs.count == 1)
        #expect(runs[0].text == "ab")
        #expect(runs[0].runs.map(\.style.fontSize) == [14, 20])
    }

    @Test func aPlainRunHasNoPieces() {
        let box = RenderText(text: "plain", style: base)
        let runs = drawnRuns(box)

        #expect(runs.count == 1)
        #expect(runs[0].runs.isEmpty)
    }

    @Test func aRichRunRoundTripsThroughThePictureCodec() throws {
        let pieces = [StyledRun(text: "x", style: base), StyledRun(text: "y", style: TextStyle(fontSize: 9))]
        let run = TextRun(text: "xy", style: base, width: 50, height: 20, runs: pieces)
        let recorded = Picture(commands: [.drawText(run)])
        let decoded = try PictureCodec.decode(PictureCodec.encode(recorded))

        #expect(decoded == recorded)
    }

    /// The leaf element under a component chain: `Text` builds a `TextLeaf`, which is a leaf element.
    private func topLeaf(_ element: Element) -> Element {
        if let component = element as? ComponentElement, let child = component.child {
            return topLeaf(child)
        }
        return element
    }
}
