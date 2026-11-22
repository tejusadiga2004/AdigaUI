#if os(macOS) || os(Windows)
import Testing

import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
@testable import AdigaSkia

/// Opaque blue, used as the shadow color.
private let shadowBlue = Color(value: 0xFF00_00FF)

private func square(_ left: Double, _ top: Double, _ size: Double) -> Path {
    var path = Path()
    path.addRect(.fromLTWH(left, top, size, size))
    return path
}

private func render(_ picture: Picture, width: Int, height: Int) -> Framebuffer {
    var framebuffer = Framebuffer(width: width, height: height, fill: .transparent)
    SkiaBackend().render(picture, into: &framebuffer)
    return framebuffer
}

@Suite struct SkiaShadowTests {
    @Test func unblurredShadowFillsTheOffsetSquare() {
        // The 4x4 square at (0, 0) moves to (2, 0)-(6, 4): columns 2 to 5 are covered.
        let shadow = Shadow(color: shadowBlue, offset: Offset(dx: 2, dy: 0), blurRadius: 0)
        let framebuffer = render(
            Picture(commands: [.drawShadow(square(0, 0, 4), shadow)]), width: 8, height: 4)

        for y in 0..<4 {
            for x in 2..<6 {
                #expect(framebuffer.color(x: x, y: y) == shadowBlue)
            }
            #expect(framebuffer.color(x: 0, y: y).alpha == 0)
            #expect(framebuffer.color(x: 1, y: y).alpha == 0)
            #expect(framebuffer.color(x: 6, y: y).alpha == 0)
            #expect(framebuffer.color(x: 7, y: y).alpha == 0)
        }
    }

    @Test func blurredShadowHasPartialAlphaAtItsEdge() {
        // Sigma is blurRadius / 2 = 1. The square covers columns 4 to 7 of a 12x12 buffer.
        let shadow = Shadow(color: shadowBlue, offset: Offset(dx: 0, dy: 0), blurRadius: 2)
        let framebuffer = render(
            Picture(commands: [.drawShadow(square(4, 4, 4), shadow)]), width: 12, height: 12)

        // Column 3 is half a pixel outside the edge, so its alpha is partial.
        let edge = framebuffer.color(x: 3, y: 6).alpha
        #expect(edge > 0)
        #expect(edge < 255)

        // The center is well inside the square, so it keeps the shadow color at high alpha.
        let center = framebuffer.color(x: 5, y: 5)
        #expect(center.alpha > 200)
        #expect(center.red == shadowBlue.red)
        #expect(center.green == shadowBlue.green)
        #expect(center.blue == shadowBlue.blue)
    }

    @Test func zeroBlurShadowLeavesTheOriginalPositionUncovered() {
        // The square moves from (0, 0)-(4, 4) to (4, 0)-(8, 4), so the original columns stay transparent.
        let shadow = Shadow(color: shadowBlue, offset: Offset(dx: 4, dy: 0), blurRadius: 0)
        let framebuffer = render(
            Picture(commands: [.drawShadow(square(0, 0, 4), shadow)]), width: 8, height: 4)

        for y in 0..<4 {
            for x in 0..<4 {
                #expect(framebuffer.color(x: x, y: y).alpha == 0)
            }
            #expect(framebuffer.color(x: 4, y: y) == shadowBlue)
        }
    }
}
#endif
