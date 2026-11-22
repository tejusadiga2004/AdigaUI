#if os(macOS) || os(Windows)
import Testing

import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
@testable import AdigaSkia

private let red = Color(value: 0xFFFF_0000)
private let blue = Color(value: 0xFF00_00FF)

private func render(_ picture: Picture, width: Int, height: Int) -> Framebuffer {
    var framebuffer = Framebuffer(width: width, height: height, fill: .transparent)
    SkiaBackend().render(picture, into: &framebuffer)
    return framebuffer
}

/// True when each channel of `c` is within `tolerance` (0-255 scale) of the expected value.
private func near(_ c: Color, red r: Int, green g: Int, blue b: Int, tolerance: Int = 8) -> Bool {
    abs(Int(c.red) - r) <= tolerance && abs(Int(c.green) - g) <= tolerance && abs(Int(c.blue) - b) <= tolerance
}

@Suite struct SkiaGradientsAndLayersTests {
    @Test func radialGradientRunsFromCenterColorToEdgeColor() {
        // 21 x 21 canvas, center (10.5, 10.5), radius 10: the center pixel is red and the pixel at the edge is blue.
        var canvas = Canvas()
        let paint = Paint(
            shader: .radialGradient(
                center: Offset(dx: 10.5, dy: 10.5), radius: 10,
                colors: [red, blue], stops: [0, 1], tileMode: .clamp))
        canvas.drawRect(.fromLTWH(0, 0, 21, 21), paint)
        let framebuffer = render(canvas.finish(), width: 21, height: 21)

        #expect(near(framebuffer.color(x: 10, y: 10), red: 255, green: 0, blue: 0, tolerance: 16))
        #expect(near(framebuffer.color(x: 0, y: 10), red: 0, green: 0, blue: 255, tolerance: 16))
        // Outside the radius the last color is clamped.
        #expect(near(framebuffer.color(x: 0, y: 0), red: 0, green: 0, blue: 255))
    }

    @Test func sweepGradientVariesAcrossAngles() {
        // Full-turn sweep centered at (10.5, 10.5), red at 0 degrees, blue at 360. Skia's angles are clockwise
        // on screen from the positive x axis, so the right pixel is red, the bottom pixel is a quarter of the way
        // to blue, the left pixel is halfway and the top pixel is three quarters of the way.
        var canvas = Canvas()
        let paint = Paint(
            shader: .sweepGradient(
                center: Offset(dx: 10.5, dy: 10.5), startAngle: 0, endAngle: 2 * Double.pi,
                colors: [red, blue], stops: [0, 1]))
        canvas.drawRect(.fromLTWH(0, 0, 21, 21), paint)
        let framebuffer = render(canvas.finish(), width: 21, height: 21)

        #expect(near(framebuffer.color(x: 20, y: 10), red: 255, green: 0, blue: 0, tolerance: 16))
        #expect(near(framebuffer.color(x: 10, y: 20), red: 191, green: 0, blue: 64, tolerance: 16))
        #expect(near(framebuffer.color(x: 0, y: 10), red: 128, green: 0, blue: 128, tolerance: 16))
        #expect(near(framebuffer.color(x: 10, y: 0), red: 64, green: 0, blue: 191, tolerance: 16))
    }

    @Test func grayscaleLayerTurnsRedIntoEqualChannels() {
        // Rec. 709 luma of pure red is 0.2126 * 255, about 54. All three channels must match.
        var canvas = Canvas()
        canvas.saveLayer(LayerEffects(colorFilter: .grayscale))
        canvas.drawRect(.fromLTWH(0, 0, 4, 4), Paint(color: red))
        canvas.restore()
        let framebuffer = render(canvas.finish(), width: 4, height: 4)

        let c = framebuffer.color(x: 1, y: 1)
        #expect(c.red == c.green)
        #expect(c.green == c.blue)
        #expect(abs(Int(c.red) - 54) <= 2)
        #expect(c.alpha == 255)
    }

    @Test func blurLayerDoesNotCrashAndKeepsCenterColored() {
        // The software backend ignores image filters, so this only checks the Skia output.
        var canvas = Canvas()
        canvas.saveLayer(LayerEffects(imageFilter: .blur(sigmaX: 1, sigmaY: 1)))
        canvas.drawRect(.fromLTWH(2, 2, 5, 5), Paint(color: red))
        canvas.restore()
        let framebuffer = render(canvas.finish(), width: 9, height: 9)

        let c = framebuffer.color(x: 4, y: 4)
        #expect(c.alpha > 200)
        #expect(c.red > 200)
        #expect(c.green < 10)
        #expect(c.blue < 10)
    }
}
#endif
