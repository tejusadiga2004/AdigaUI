import Testing
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware

@Suite struct SoftwareBackendTests {
    private let red = Color(value: 0xFFFF_0000)
    private let blue = Color(value: 0xFF00_00FF)

    private func render(_ build: (inout Canvas) -> Void, width: Int = 40, height: Int = 40) -> Framebuffer {
        var canvas = Canvas()
        build(&canvas)
        var fb = Framebuffer(width: width, height: height, fill: .white)
        SoftwareBackend().render(canvas.finish(), into: &fb)
        return fb
    }

    @Test func integerAlignedRectIsCrisp() {
        let fb = render { $0.drawRect(.fromLTWH(10, 10, 5, 5), Paint(color: red)) }
        #expect(fb.color(x: 10, y: 10) == red)
        #expect(fb.color(x: 14, y: 14) == red)
        #expect(fb.color(x: 15, y: 14) == .white, "right edge is exclusive")
        #expect(fb.color(x: 9, y: 10) == .white)
    }

    @Test func halfPixelEdgeGivesHalfCoverage() {
        // Covers x in [0.5, 2.5): pixel 0 gets coverage 0.5.
        let fb = render { $0.drawRect(.fromLTWH(0.5, 0, 2, 1), Paint(color: red)) }
        // Red over white at 50%: green and blue are ~128.
        #expect(abs(Int(fb.color(x: 0, y: 0).green) - 128) <= 2)
        #expect(fb.color(x: 1, y: 0) == red)
    }

    @Test func sourceOverBlending() {
        var canvas = Canvas()
        canvas.drawColor(.black)
        canvas.drawRect(.fromLTWH(0, 0, 10, 10), Paint(color: Color(value: 0x80FF_FFFF)))
        var fb = Framebuffer(width: 10, height: 10)
        SoftwareBackend().render(canvas.finish(), into: &fb)
        let px = fb.color(x: 5, y: 5)
        #expect(abs(Int(px.red) - 128) <= 2)
        #expect(px.alpha == 255)
    }

    @Test func clipRestrictsDrawing() {
        let fb = render { canvas in
            canvas.save()
            canvas.clipRect(.fromLTWH(0, 0, 5, 5))
            canvas.drawRect(.fromLTWH(0, 0, 40, 40), Paint(color: red))
            canvas.restore()
        }
        #expect(fb.color(x: 2, y: 2) == red)
        #expect(fb.color(x: 6, y: 6) == .white)
    }

    @Test func translateMovesDrawing() {
        let fb = render { canvas in
            canvas.save()
            canvas.translate(Offset(dx: 20, dy: 20))
            canvas.drawRect(.fromLTWH(0, 0, 4, 4), Paint(color: blue))
            canvas.restore()
        }
        #expect(fb.color(x: 21, y: 21) == blue)
        #expect(fb.color(x: 1, y: 1) == .white)
    }

    @Test func roundedRectLeavesCornerEmpty() {
        let fb = render { $0.drawRRect(RRect(rect: .fromLTWH(0, 0, 20, 20), radius: 10), Paint(color: red)) }
        #expect(fb.color(x: 0, y: 0) == .white)
        #expect(fb.color(x: 10, y: 10) == red)
    }

    @Test func triangleFillUsesNonzeroWinding() {
        var path = Path()
        path.moveTo(Offset(dx: 0, dy: 0))
        path.lineTo(Offset(dx: 20, dy: 0))
        path.lineTo(Offset(dx: 0, dy: 20))
        path.close()
        let fb = render { $0.drawPath(path, Paint(color: red)) }
        #expect(fb.color(x: 2, y: 2) == red)
        #expect(fb.color(x: 18, y: 18) == .white)
    }

    @Test func strokedRectOnlyColorsTheBorder() {
        let fb = render { $0.drawRect(.fromLTWH(10, 10, 20, 20), Paint(color: red, style: .stroke, strokeWidth: 2)) }
        #expect(fb.color(x: 10, y: 15) == red, "left border")
        #expect(fb.color(x: 20, y: 10) == red, "top border")
        #expect(fb.color(x: 20, y: 20) == .white, "interior")
    }

    @Test func roundCapStrokeExtendsPastEndpoint() {
        var path = Path()
        path.moveTo(Offset(dx: 10, dy: 20))
        path.lineTo(Offset(dx: 30, dy: 20))
        let paint = Paint(color: red, style: .stroke, strokeWidth: 6, strokeCap: .round)
        let fb = render { $0.drawPath(path, paint) }
        #expect(fb.color(x: 10, y: 20) == red)
        // Pixel 7 is only partly covered by the cap circle, so check pixel 8, which is fully inside it.
        #expect(fb.color(x: 8, y: 20) == red, "round cap reaches past the start")
        #expect(fb.color(x: 5, y: 20) == .white)
    }
}

@Suite struct SoftwareExtensionTests {
    private let red = Color(value: 0xFFFF_0000)

    private func render(_ build: (inout Canvas) -> Void, size: Int = 40) -> Framebuffer {
        var canvas = Canvas()
        build(&canvas)
        var fb = Framebuffer(width: size, height: size, fill: .white)
        SoftwareBackend().render(canvas.finish(), into: &fb)
        return fb
    }

    @Test func evenOddLeavesHoleInNestedSquare() {
        var path = Path()
        path.addRect(.fromLTWH(0, 0, 30, 30))
        path.addRect(.fromLTWH(10, 10, 10, 10))
        path.fillRule = .evenOdd
        let fb = render { $0.drawPath(path, Paint(color: red)) }
        #expect(fb.color(x: 2, y: 2) == red)
        #expect(fb.color(x: 15, y: 15) == .white)
    }

    @Test func gradientFillVariesAcrossRect() {
        let shader = Shader.linearGradient(
            from: .zero, to: Offset(dx: 40, dy: 0),
            colors: [.black, .white], stops: [0, 1], tileMode: .clamp)
        let fb = render { $0.drawRect(.fromLTWH(0, 0, 40, 10), Paint(color: .black, shader: shader)) }
        #expect(fb.color(x: 1, y: 5).red < 40)
        #expect(fb.color(x: 38, y: 5).red > 215)
    }

    @Test func pathClipRestrictsDrawing() {
        var clip = Path()
        clip.addOval(.fromLTWH(0, 0, 40, 40))
        let fb = render { canvas in
            canvas.save()
            canvas.clipPath(clip)
            canvas.drawRect(.fromLTWH(0, 0, 40, 40), Paint(color: red))
            canvas.restore()
        }
        #expect(fb.color(x: 20, y: 20) == red)
        #expect(fb.color(x: 1, y: 1) == .white, "corner is outside the oval")
    }

    @Test func opacityLayerHalvesContent() {
        let fb = render { canvas in
            canvas.saveLayer(LayerEffects(opacity: 0.5))
            canvas.drawRect(.fromLTWH(0, 0, 40, 40), Paint(color: .black))
            canvas.restore()
        }
        #expect(abs(Int(fb.color(x: 5, y: 5).red) - 128) <= 2)
    }

    @Test func colorFilterOnLayer() {
        let fb = render { canvas in
            canvas.saveLayer(LayerEffects(colorFilter: .modulate(Color(value: 0xFF00_00FF))))
            canvas.drawRect(.fromLTWH(0, 0, 40, 40), Paint(color: .white))
            canvas.restore()
        }
        let px = fb.color(x: 5, y: 5)
        #expect(px.red == 0)
        #expect(px.blue == 255)
    }
}
