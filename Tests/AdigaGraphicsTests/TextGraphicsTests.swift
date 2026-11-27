import AdigaFoundation
import AdigaGraphics
import Testing

private let style = TextStyle(fontSize: 16)

@Suite struct ApproximateTextLayoutTests {
    @Test func shortTextIsOneLine() {
        let result = ApproximateTextLayout().layout("Hello", style: style, maxWidth: 500)
        #expect(result.lineCount == 1)
        #expect(abs(result.width - 5 * 8.8) < 0.001)
        #expect(abs(result.height - 19.2) < 0.001)
    }

    @Test func wrapsAtSpacesWithinTheWidth() {
        let result = ApproximateTextLayout().layout("Hello adiga text layout world", style: style, maxWidth: 120)
        #expect(result.lineCount == 3)
        #expect(result.width <= 120)
    }

    @Test func lineBreaksStartNewLines() {
        let result = ApproximateTextLayout().layout("one\ntwo", style: style, maxWidth: 500)
        #expect(result.lineCount == 2)
    }

    @Test func emptyTextHasZeroWidth() {
        let result = ApproximateTextLayout().layout("", style: style, maxWidth: 120)
        #expect(result.width == 0)
        #expect(result.lineCount == 1)
    }
}

@Suite struct TextCanvasTests {
    @Test func drawTextRecordsOneCommand() {
        var canvas = Canvas()
        let run = TextRun(text: "Hi", style: style, width: 40, height: 20)
        canvas.drawText(run)
        #expect(canvas.finish().commands == [.drawText(run)])
    }

    @Test func boundsCoverTheRunAtItsSize() {
        var canvas = Canvas()
        canvas.translate(Offset(dx: 10, dy: 5))
        canvas.drawText(TextRun(text: "Hi", style: style, width: 40, height: 20))
        let bounds = canvas.finish().bounds
        #expect(bounds == Rect.fromLTWH(10, 5, 40, 20))
    }

    @Test func pictureCodecRoundTripsTextRuns() throws {
        var canvas = Canvas()
        let styled = TextStyle(fontFamily: "Helvetica", fontSize: 13, weight: .bold, italic: true, color: .white)
        canvas.drawText(TextRun(text: "Héllo\nworld", style: styled, width: 90, height: 40))
        canvas.drawText(TextRun(text: "", style: TextStyle(), width: 10, height: 10))
        let picture = canvas.finish()
        let decoded = try PictureCodec.decode(PictureCodec.encode(picture))
        #expect(decoded == picture)
    }
}

@Suite struct TextCaretTests {
    @Test func approximateCaretPositionsAreGlyphMultiples() {
        let engine = ApproximateTextLayout()
        #expect(engine.caretX("abc", style: style, utf16Offset: 0) == 0)
        #expect(abs(engine.caretX("abc", style: style, utf16Offset: 2) - 2 * 8.8) < 0.001)
    }

    @Test func approximateOffsetRoundTripsThroughX() {
        let engine = ApproximateTextLayout()
        let x = engine.caretX("abcd", style: style, utf16Offset: 3)
        #expect(engine.utf16Offset("abcd", style: style, atX: x) == 3)
        #expect(engine.utf16Offset("abcd", style: style, atX: 999) == 4)
        #expect(engine.utf16Offset("abcd", style: style, atX: -5) == 0)
    }
}
