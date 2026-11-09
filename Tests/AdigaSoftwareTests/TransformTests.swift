import Testing
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware

@Suite struct TransformRasterTests {
    private let red = Color(value: 0xFFFF_0000)

    private func render(_ build: (inout Canvas) -> Void, size: Int = 40) -> Framebuffer {
        var canvas = Canvas()
        build(&canvas)
        var fb = Framebuffer(width: size, height: size, fill: .white)
        SoftwareBackend().render(canvas.finish(), into: &fb)
        return fb
    }

    @Test func scaleStretchesRect() {
        let fb = render { c in
            c.translate(Offset(dx: 20, dy: 0))
            c.transform(.scale(2, 1))
            c.drawRect(.fromLTWH(0, 0, 5, 5), Paint(color: red))
        }
        #expect(fb.color(x: 25, y: 2) == red, "x 20..30 after scale")
        #expect(fb.color(x: 35, y: 2) == .white)
    }

    @Test func rotationAfterTranslate() {
        // Rect (0,0,5,5) rotated 90 degrees maps to x in [-5,0], y in [0,5]; translated by (20,20).
        let fb = render { c in
            c.translate(Offset(dx: 20, dy: 20))
            c.transform(.rotationZ(.pi / 2))
            c.drawRect(.fromLTWH(0, 0, 5, 5), Paint(color: red))
        }
        #expect(fb.color(x: 17, y: 22) == red)
        #expect(fb.color(x: 25, y: 22) == .white)
    }

    @Test func rotatedClipRestrictsDrawing() {
        // A 10x10 square rotated 45 degrees about the origin. Device (3,8) is inside it; (13,1) is outside.
        let fb = render { c in
            c.save()
            c.transform(.rotationZ(.pi / 4))
            c.clipRect(.fromLTWH(0, 0, 10, 10))
            c.drawRect(.fromLTWH(-20, -20, 60, 60), Paint(color: red))
            c.restore()
        }
        #expect(fb.color(x: 3, y: 8) == red)
        #expect(fb.color(x: 13, y: 1) == .white)
    }

    @Test func gradientSampledInLocalSpace() {
        // Gradient runs 0...40 in local x. Under a 2x scale it must still span the local range.
        let shader = Shader.linearGradient(
            from: .zero, to: Offset(dx: 40, dy: 0),
            colors: [.black, .white], stops: [0, 1], tileMode: .clamp)
        let fb = render { c in
            c.transform(.scale(2, 1))
            c.drawRect(.fromLTWH(0, 0, 20, 10), Paint(color: .black, shader: shader))
        }
        // Device x = 2 * local x, so device x 38 is local 19 -> about 47% gray.
        #expect(abs(Int(fb.color(x: 38, y: 5).red) - 121) <= 4)
        #expect(fb.color(x: 1, y: 5).red < 10)
    }

    @Test func backdropLayerIsRecordedAndDrawsChildren() {
        let fb = render { c in
            c.saveLayer(LayerEffects(backdropFilter: .blur(sigmaX: 2, sigmaY: 2)))
            c.drawRect(.fromLTWH(0, 0, 10, 10), Paint(color: red))
            c.restore()
        }
        #expect(fb.color(x: 5, y: 5) == red, "children still draw; backdrop blur is not applied by this backend")
    }
}

@Suite struct TransformLayerTests {
    @Test func transformLayerFlattensToTransformCommand() {
        let layer = Layer.transform(.scale(2, 2), [.picture(Picture(commands: [.drawColor(.black)]))])
        #expect(layer.flatten().commands.contains(.transform(.scale(2, 2))))
    }

    @Test func pictureBoundsHonorTransforms() throws {
        var c = Canvas()
        c.save()
        c.translate(Offset(dx: 10, dy: 10))
        c.transform(.scale(2, 2))
        c.drawRect(.fromLTWH(0, 0, 5, 5), Paint(color: .black))
        c.restore()
        let bounds = try #require(c.finish().bounds)
        #expect(bounds == Rect(left: 10, top: 10, right: 20, bottom: 20))
    }

    @Test func sceneBuilderPushesTransform() {
        var builder = SceneBuilder()
        builder.pushTransform(.scale(3, 3))
        builder.addPicture(Picture(commands: [.drawColor(.black)]))
        let commands = builder.build().flatten().commands
        #expect(commands.contains(.transform(.scale(3, 3))))
        #expect(commands.filter { $0 == .restore }.count == commands.filter { $0 == .save }.count)
    }
}
