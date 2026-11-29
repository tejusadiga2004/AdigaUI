import AdigaFoundation
import AdigaGraphics
import Testing

@Suite struct TextLineLimitTests {
    private let style = TextStyle(fontSize: 10)

    @Test func approximateLayoutStopsAtTheLineLimit() {
        let engine = ApproximateTextLayout()
        // Six words wrap to several lines at this width, so a limit of two is the binding constraint.
        let unlimited = engine.layout("one two three four five six", style: style, maxWidth: 60)
        #expect(unlimited.lineCount > 2)
        let limited = engine.layout("one two three four five six", style: style, maxWidth: 60, maxLines: 2)
        #expect(limited.lineCount == 2)
        #expect(limited.height == 2 * 10 * ApproximateTextLayout.lineHeightFactor)
    }

    @Test func aLimitLargerThanTheTextChangesNothing() {
        let engine = ApproximateTextLayout()
        let plain = engine.layout("one two", style: style, maxWidth: 200)
        let limited = engine.layout("one two", style: style, maxWidth: 200, maxLines: 5)
        #expect(plain == limited)
    }

    @Test func pictureCodecKeepsTheLineLimitAndAlignment() throws {
        var canvas = Canvas()
        canvas.drawText(TextRun(text: "Long text", style: style, width: 90, height: 20, maxLines: 1, alignment: .center))
        canvas.drawText(TextRun(text: "Right", style: style, width: 90, height: 20, maxLines: nil, alignment: .end))
        let picture = canvas.finish()
        let decoded = try PictureCodec.decode(PictureCodec.encode(picture))
        #expect(decoded == picture)
    }
}
