#if os(macOS)
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSkia
import Testing

/// Text through SkParagraph (E12-S2, E12-S3). macOS only: the shim has no text on other platforms yet.
@Suite struct SkiaTextTests {
    private let style = TextStyle(fontSize: 16)

    @Test func measuresTextWrappedByParagraph() {
        let result = SkiaTextLayout().layout("Hello adiga text layout world", style: style, maxWidth: 120)
        #expect(result.lineCount == 2)
        #expect(result.width <= 120)
        #expect(result.height > 30 && result.height < 40)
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
}
#endif
