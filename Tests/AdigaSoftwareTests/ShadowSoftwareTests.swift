import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware
import Testing

@Suite struct ShadowSoftwareTests {
    @Test func shadowIsFilledAtItsOffsetAndTheOriginalIsNotDrawn() {
        let shadowColor = Color(value: 0xFF00_00FF)
        var square = Path()
        square.addRect(.fromLTWH(0, 0, 4, 4))
        var canvas = Canvas()
        canvas.drawShadow(square, Shadow(color: shadowColor, offset: Offset(dx: 2, dy: 0), blurRadius: 0))
        var fb = Framebuffer(width: 10, height: 10)
        SoftwareBackend().render(canvas.finish(), into: &fb)

        // The shadow covers x in [2, 6) and y in [0, 4).
        for y in 0..<4 {
            for x in 2..<6 {
                #expect(fb.color(x: x, y: y) == shadowColor, "pixel (\(x), \(y)) should be shadow")
            }
        }
        // The original square's uncovered columns stay transparent, and so does everything outside the shadow.
        #expect(fb.color(x: 0, y: 0).alpha == 0)
        #expect(fb.color(x: 1, y: 3).alpha == 0)
        #expect(fb.color(x: 6, y: 0).alpha == 0)
        #expect(fb.color(x: 3, y: 4).alpha == 0)
    }
}
