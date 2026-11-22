#if os(macOS) || os(Windows)
import Testing

import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware
@testable import AdigaSkia

/// 2 x 1 image: red then blue.
private let twoByOne = RasterImage(
    width: 2, height: 1,
    rgba: [
        255, 0, 0, 255,
        0, 0, 255, 255,
    ])

/// 2 x 2 black and white checkerboard, row-major.
private let checker = RasterImage(
    width: 2, height: 2,
    rgba: [
        0, 0, 0, 255, 255, 255, 255, 255,
        255, 255, 255, 255, 0, 0, 0, 255,
    ])

private func render(_ backend: some RenderBackend, _ picture: Picture, width: Int, height: Int) -> Framebuffer {
    var framebuffer = Framebuffer(width: width, height: height, fill: .transparent)
    backend.render(picture, into: &framebuffer)
    return framebuffer
}

@Suite struct SkiaDrawImageTests {
    @Test func stretchesEachPixelOfTheImage() {
        var canvas = Canvas()
        canvas.drawImage(twoByOne, in: .fromLTWH(0, 0, 4, 1))
        let framebuffer = render(SkiaBackend(), canvas.finish(), width: 4, height: 1)

        #expect(framebuffer.color(x: 0, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 1, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 2, y: 0) == Color(value: 0xFF00_00FF))
        #expect(framebuffer.color(x: 3, y: 0) == Color(value: 0xFF00_00FF))
    }

    @Test func respectsTheClip() {
        var canvas = Canvas()
        canvas.clipRect(.fromLTWH(0, 0, 2, 1))
        canvas.drawImage(twoByOne, in: .fromLTWH(0, 0, 4, 1))
        let framebuffer = render(SkiaBackend(), canvas.finish(), width: 4, height: 1)

        #expect(framebuffer.color(x: 1, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 2, y: 0).opacity == 0)
    }

    @Test func checkerboardMatchesSoftwareBackend() {
        var canvas = Canvas()
        canvas.drawImage(checker, in: .fromLTWH(0, 0, 4, 4))
        let picture = canvas.finish()
        let skia = render(SkiaBackend(), picture, width: 4, height: 4)
        let software = render(SoftwareBackend(), picture, width: 4, height: 4)

        // Reports the count rather than failing on the first pixel, so a partial mismatch is visible in full.
        var differing = 0
        for y in 0..<4 {
            for x in 0..<4 where skia.color(x: x, y: y) != software.color(x: x, y: y) {
                differing += 1
            }
        }
        if differing > 0 {
            Issue.record("\(differing) of 16 pixels differ between SkiaBackend and SoftwareBackend")
        }
    }

    @Test func zeroWidthDestinationDrawsNothing() {
        var canvas = Canvas()
        canvas.drawImage(twoByOne, in: .fromLTWH(0, 0, 0, 1))
        let framebuffer = render(SkiaBackend(), canvas.finish(), width: 4, height: 1)

        #expect(framebuffer == Framebuffer(width: 4, height: 1, fill: .transparent))
    }
}
#endif
