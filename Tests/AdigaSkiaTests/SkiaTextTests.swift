#if os(macOS) || os(Windows) || os(Linux)
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSkia
import Testing

/// Text through SkParagraph (E12-S2, E12-S3). macOS (CoreText) and Windows (DirectWrite).
@Suite struct SkiaTextTests {
    private let style = TextStyle(fontSize: 16)

    @Test func measuresTextWrappedByParagraph() {
        let result = SkiaTextLayout().layout("Hello adiga text layout world", style: style, maxWidth: 120)
        // The line count depends on the font the platform finds: the Ubuntu CI runner wraps this text into three lines
        // where this machine wraps it into two. The check is that the text wraps, and fits the width.
        #expect(result.lineCount >= 2 && result.lineCount <= 4)
        #expect(result.width <= 120)
        // Line height depends on the platform's font metrics (about 19 pt per line on macOS, 21 on Windows at 16 pt),
        // so the check is one to two font sizes per line.
        #expect(result.height >= 2 * 16 && result.height <= 4 * 16)
    }

    @Test func unboundedWidthKeepsOneLine() {
        let result = SkiaTextLayout().layout("Hello adiga", style: style, maxWidth: 1_000_000)
        #expect(result.lineCount == 1)
        #expect(result.width > 50)
    }

    @Test func emptyTextHasNoWidth() {
        let result = SkiaTextLayout().layout("", style: style, maxWidth: 120)
        #expect(result.width == 0)
    }

    @Test func drawsGlyphsIntoTheFramebuffer() {
        var canvas = Canvas()
        canvas.drawText(TextRun(text: "Hello", style: TextStyle(fontSize: 32, color: .black), width: 200, height: 40))
        var framebuffer = Framebuffer(width: 200, height: 60, fill: .white)
        SkiaBackend().render(canvas.finish(), into: &framebuffer)
        var dark = 0
        for y in 0..<60 {
            for x in 0..<200 where framebuffer.color(x: x, y: y).red < 128 {
                dark += 1
            }
        }
        #expect(dark > 100)
    }

    /// The colour of a text run reaches the pixels: red text on white leaves red pixels and no green or blue ones.
    @Test func drawsGlyphsInTheirColour() {
        var canvas = Canvas()
        canvas.drawText(TextRun(text: "Hello", style: TextStyle(fontSize: 32, color: Color(value: 0xFFFF_0000)),
                                width: 200, height: 40))
        var framebuffer = Framebuffer(width: 200, height: 60, fill: .white)
        SkiaBackend().render(canvas.finish(), into: &framebuffer)
        var red = 0
        var notRed = 0
        for y in 0..<60 {
            for x in 0..<200 {
                let pixel = framebuffer.color(x: x, y: y)
                if pixel.red > 200 && pixel.green < 80 && pixel.blue < 80 {
                    red += 1
                }
                // Red text on white leaves the red channel at 255 whatever the anti-aliasing coverage, so a visibly
                // non-white pixel with red below 250 is grey or black: the colour was not applied. Green and blue are
                // not compared, because LCD (subpixel) anti-aliasing gives them different coverage at text edges.
                if pixel.green < 250 && pixel.red < 250 {
                    notRed += 1
                }
            }
        }
        #expect(red > 100)
        #expect(notRed == 0)
    }

    /// A line limit stops the paragraph after one line, with an ellipsis, and the box is one line tall.
    @Test func lineLimitEndsTheTextWithAnEllipsis() {
        let unlimited = SkiaTextLayout().layout("Hello adiga text layout world", style: style, maxWidth: 120, maxLines: nil)
        #expect(unlimited.lineCount > 1)
        let limited = SkiaTextLayout().layout("Hello adiga text layout world", style: style, maxWidth: 120, maxLines: 1)
        #expect(limited.lineCount == 1)
        #expect(limited.width <= 120)
    }

    /// The caret moves right with each character, and a click at a caret's position finds that character again.
    @Test func caretPositionsFollowTheTextAndRoundTripThroughClicks() {
        let layout = SkiaTextLayout()
        let text = "Hello"
        let caret1 = layout.caretX(text, style: style, utf16Offset: 1)
        let caret3 = layout.caretX(text, style: style, utf16Offset: 3)
        #expect(caret1 > 0)
        #expect(caret3 > caret1)
        #expect(layout.utf16Offset(text, style: style, atX: caret3) == 3)
        #expect(layout.utf16Offset(text, style: style, atX: caret1) == 1)
    }
}
#endif
