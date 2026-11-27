import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import Testing

@testable import AdigaFramework

/// 16 pt text measured by the approximate engine: a glyph is 8.8 wide and a line is 19.2 tall. Under a 120-point
/// limit the sample wraps to three lines of at most 11 glyphs ("Hello adiga", "text layout", "world").
private let sample = "Hello adiga text layout world"
private let sampleStyle = TextStyle(fontSize: 16)

/// Lays out `box` under `constraints` and returns it, so the test can read `size`.
@MainActor
private func laidOut(_ box: RenderText, _ constraints: BoxConstraints) -> RenderText {
    box.layout(constraints, parentUsesSize: true)
    return box
}

@Suite @MainActor struct RenderTextTests {
    @Test func wrapsAtTheMaximumWidth() {
        let box = laidOut(RenderText(text: sample, style: sampleStyle), BoxConstraints(maxWidth: 120, maxHeight: 500))
        #expect(abs(box.size.height - 57.6) < 0.001)
        #expect(abs(box.size.width - 96.8) < 0.001)
        #expect(box.wrapWidth == 120)
    }

    @Test func staysOnOneLineWithoutAMaximumWidth() {
        let box = laidOut(RenderText(text: sample, style: sampleStyle), BoxConstraints())
        #expect(abs(box.size.height - 19.2) < 0.001)
        // The wrap width leaves a point of slack past the natural width, so the last word cannot wrap.
        #expect(box.wrapWidth > box.size.width)
    }

    @Test func paintsOneTextRunAtItsWrapWidth() {
        let box = laidOut(RenderText(text: sample, style: sampleStyle), BoxConstraints(maxWidth: 120, maxHeight: 500))
        var canvas = Canvas()
        box.paint(into: &canvas, offset: Offset(dx: 4, dy: 6))
        let picture = canvas.finish()
        let runs = picture.commands.compactMap { command -> TextRun? in
            if case .drawText(let run) = command { return run }
            return nil
        }
        #expect(runs == [TextRun(text: sample, style: sampleStyle, width: 120, height: box.size.height)])
    }

    @Test func emptyTextPaintsNothing() {
        let box = laidOut(RenderText(text: "", style: sampleStyle), BoxConstraints(maxWidth: 120, maxHeight: 500))
        var canvas = Canvas()
        box.paint(into: &canvas, offset: .zero)
        #expect(canvas.finish().isEmpty)
    }

    @Test func changingTheTextRelaysOut() {
        let box = laidOut(RenderText(text: "a", style: sampleStyle), BoxConstraints(maxWidth: 120, maxHeight: 500))
        #expect(box.size.width < 20)
        box.text = sample
        #expect(box.needsLayout)
    }
}

@Suite @MainActor struct TextStyleTests {
    @Test func fontWeightIsClampedToTheCssScale() {
        #expect(FontWeight(50).value == 100)
        #expect(FontWeight(1200).value == 900)
        #expect(FontWeight.bold.value == 700)
    }

    @Test func defaultTextStyleNotifiesOnlyWhenTheStyleChanges() {
        let base = DefaultTextStyle(style: sampleStyle)
        #expect(!base.updateShouldNotify(DefaultTextStyle(style: sampleStyle)))
        #expect(base.updateShouldNotify(DefaultTextStyle(style: TextStyle(fontSize: 20))))
    }
}
