import Testing
@testable import AdigaGraphics
import AdigaFoundation

@Suite struct PathGeometryTests {
    @Test func boundsOfCurveAreTight() throws {
        var path = Path()
        path.moveTo(Offset(dx: 0, dy: 0))
        path.cubicTo(control1: Offset(dx: 0, dy: 50), control2: Offset(dx: 10, dy: 50), to: Offset(dx: 10, dy: 0))
        let bounds = try #require(path.bounds)
        #expect(abs(bounds.top) < 1e-9)
        // The curve peaks at 0.75 * 50 = 37.5, below the control point at 50.
        #expect(abs(bounds.bottom - 37.5) < 0.5)
    }

    @Test func containsHonorsFillRule() {
        // Two nested squares: the inner one is a hole under even-odd.
        var path = Path()
        path.addRect(.fromLTWH(0, 0, 100, 100))
        path.addRect(.fromLTWH(25, 25, 50, 50))
        #expect(path.contains(Offset(dx: 50, dy: 50)))
        path.fillRule = .evenOdd
        #expect(!path.contains(Offset(dx: 50, dy: 50)))
        #expect(path.contains(Offset(dx: 10, dy: 10)))
    }

    @Test func arcQuarterEndsAtExpectedPoint() throws {
        var path = Path()
        path.addArc(.fromLTWH(0, 0, 20, 20), startAngle: 0, sweepAngle: .pi / 2)
        let end = try #require(path.flattened().first?.points.last)
        #expect(abs(end.dx - 10) < 1e-9)
        #expect(abs(end.dy - 20) < 1e-9)
    }
}

@Suite struct ShaderTests {
    @Test func linearGradientEndpointsAndMidpoint() {
        let shader = Shader.linearGradient(
            from: Offset(dx: 0, dy: 0), to: Offset(dx: 100, dy: 0),
            colors: [.black, .white], stops: [0, 1], tileMode: .clamp)
        #expect(shader.color(at: Offset(dx: 0, dy: 0)) == .black)
        #expect(shader.color(at: Offset(dx: 100, dy: 0)) == .white)
        #expect(abs(Int(shader.color(at: Offset(dx: 50, dy: 0)).red) - 128) <= 1)
        #expect(shader.color(at: Offset(dx: 200, dy: 0)) == .white, "clamped beyond the end")
    }

    @Test func repeatedTileWrapsAround() {
        let shader = Shader.linearGradient(
            from: .zero, to: Offset(dx: 10, dy: 0),
            colors: [.black, .white], stops: [0, 1], tileMode: .repeated)
        #expect(abs(Int(shader.color(at: Offset(dx: 15, dy: 0)).red) - 128) <= 1)
    }

    @Test func grayscaleColorFilter() {
        let out = ColorFilter.grayscale.apply(to: Color(alpha: 255, red: 255, green: 0, blue: 0))
        #expect(out.red == out.green)
        #expect(out.green == out.blue)
        #expect(abs(Int(out.red) - 54) <= 1)
    }
}

@Suite struct SceneBuilderTests {
    @Test func builderNestsAndClosesOpenLayers() {
        var builder = SceneBuilder()
        builder.pushOffset(Offset(dx: 5, dy: 5))
        builder.pushOpacity(0.5)
        builder.addPicture(Picture(commands: [.drawColor(.black)]))
        let commands = builder.build().flatten().commands

        #expect(commands.first == .save)
        #expect(commands.contains(.saveLayer(LayerEffects(opacity: 0.5))))
        #expect(commands.contains(.translate(Offset(dx: 5, dy: 5))))
        let opens = commands.filter { $0 == .save || $0 == .saveLayer(LayerEffects(opacity: 0.5)) }.count
        #expect(commands.filter { $0 == .restore }.count == opens)
    }
}

@Suite struct ImageCacheTests {
    @Test func evictsLeastRecentlyUsed() {
        let cache = ImageCache(byteLimit: 8)
        cache.insert(RasterImage(width: 1, height: 1, rgba: [0, 0, 0, 255]), forKey: "a")
        cache.insert(RasterImage(width: 1, height: 1, rgba: [1, 1, 1, 255]), forKey: "b")
        _ = cache.image(forKey: "a")   // touch "a" so "b" is the eviction candidate
        cache.insert(RasterImage(width: 1, height: 1, rgba: [2, 2, 2, 255]), forKey: "c")
        #expect(cache.image(forKey: "a") != nil)
        #expect(cache.image(forKey: "b") == nil)
        #expect(cache.totalBytes <= 8)
    }

    @Test func rawFactoryRoundTrip() throws {
        let bytes: [UInt8] = [0, 0, 0, 1, 0, 0, 0, 1, 9, 8, 7, 6]
        let image = try RawRGBAImageFactory().decode(bytes)
        #expect(image.width == 1)
        #expect(image.rgba == [9, 8, 7, 6])
        #expect(throws: ImageDecodeError.truncated) {
            try RawRGBAImageFactory().decode([0, 0, 0, 1])
        }
    }
}
