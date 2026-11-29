#if os(macOS) || os(Windows)
import Testing
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware
@testable import AdigaSkia

/// Compares SkiaBackend with SoftwareBackend (the reference) on the same Picture, per 8-bit channel.
///
/// Hard-edged scenes (pixel-aligned rects, clips, gradients, layers) must match within `hardEdgeTolerance`.
/// Anti-aliased edges (curves, diagonals, fractional rects, strokes) use `antiAliasedTolerance`: the software
/// backend samples 4 sub-scanlines per pixel, so its edge coverage can be off by up to 1/8 of the contrast
/// across the edge (32 levels at full contrast). Skia uses its own supersampling, so the two differ within that bound.
private let hardEdgeTolerance = 3
private let antiAliasedTolerance = 32

private func render(_ backend: some RenderBackend, _ picture: Picture, width: Int, height: Int) -> Framebuffer {
    var fb = Framebuffer(width: width, height: height, fill: .white)
    backend.render(picture, into: &fb)
    return fb
}

/// Largest absolute per-channel difference between two framebuffers of the same size.
private func maxChannelDifference(_ a: Framebuffer, _ b: Framebuffer) -> Int {
    precondition(a.width == b.width && a.height == b.height)
    var worst = 0
    for i in 0..<a.pixels.count {
        let d = abs(Int(a.pixels[i]) - Int(b.pixels[i]))
        if d > worst { worst = d }
    }
    return worst
}

private func expectMatch(_ picture: Picture, tolerance: Int, width: Int = 64, height: Int = 64) {
    let skia = render(SkiaBackend(), picture, width: width, height: height)
    let software = render(SoftwareBackend(), picture, width: width, height: height)
    let diff = maxChannelDifference(skia, software)
    #expect(diff <= tolerance, "max channel difference \(diff) exceeds \(tolerance)")
}

private func rectPaint(_ color: Color, style: PaintStyle = .fill, width: Double = 1) -> Paint {
    Paint(color: color, style: style, strokeWidth: width, strokeCap: .round, strokeJoin: .round)
}

@Suite struct SkiaBackendTests {
    @Test func nameIsSkia() {
        #expect(SkiaBackend().name == "skia")
    }

    @Test func emptyPictureLeavesFramebufferUnchanged() {
        let picture = Picture(commands: [])
        let skia = render(SkiaBackend(), picture, width: 8, height: 8)
        #expect(skia == Framebuffer(width: 8, height: 8, fill: .white))
    }

    @Test func alignedFilledRectsMatchSoftware() {
        var canvas = Canvas()
        canvas.drawRect(Rect(left: 4, top: 4, right: 30, bottom: 20), rectPaint(.init(value: 0xFFD03020)))
        canvas.drawRect(Rect(left: 20, top: 30, right: 60, bottom: 50), rectPaint(.init(value: 0x8000A0FF)))
        expectMatch(canvas.finish(), tolerance: hardEdgeTolerance)
    }

    @Test func translateAndScaleMatchSoftware() {
        var canvas = Canvas()
        canvas.save()
        canvas.translate(Offset(dx: 10, dy: 6))
        canvas.transform(Matrix4.scale(2, 1.5))
        canvas.drawRect(Rect(left: 0, top: 0, right: 12, bottom: 8), rectPaint(.init(value: 0xFF206040)))
        canvas.restore()
        canvas.drawRect(Rect(left: 40, top: 40, right: 50, bottom: 50), rectPaint(.init(value: 0xFF000000)))
        expectMatch(canvas.finish(), tolerance: hardEdgeTolerance)
    }

    @Test func roundedRectMatchesSoftware() {
        var canvas = Canvas()
        let rr = RRect(rect: Rect(left: 8, top: 8, right: 56, bottom: 40), radius: 10)
        canvas.drawRRect(rr, rectPaint(.init(value: 0xFF3050D0)))
        expectMatch(canvas.finish(), tolerance: antiAliasedTolerance)
    }

    @Test func pathFillMatchesSoftware() {
        var path = Path()
        path.moveTo(Offset(dx: 32, dy: 6))
        path.lineTo(Offset(dx: 58, dy: 56))
        path.lineTo(Offset(dx: 6, dy: 56))
        path.close()
        var canvas = Canvas()
        canvas.drawPath(path, rectPaint(.init(value: 0xFF10A040)))
        expectMatch(canvas.finish(), tolerance: antiAliasedTolerance)
    }

    @Test func strokesMatchSoftware() {
        var canvas = Canvas()
        canvas.drawRect(
            Rect(left: 8, top: 8, right: 40, bottom: 40), rectPaint(.init(value: 0xFF800080), style: .stroke, width: 4))
        var path = Path()
        path.moveTo(Offset(dx: 10, dy: 56))
        path.lineTo(Offset(dx: 30, dy: 46))
        path.lineTo(Offset(dx: 54, dy: 58))
        canvas.drawPath(path, rectPaint(.init(value: 0xFF000000), style: .stroke, width: 3))
        expectMatch(canvas.finish(), tolerance: antiAliasedTolerance)
    }

    @Test func clipsMatchSoftware() {
        // A pixel-aligned rectangle clip has hard edges, so Skia and the software backend agree exactly.
        var canvas = Canvas()
        canvas.save()
        canvas.clipRect(Rect(left: 10, top: 10, right: 50, bottom: 50))
        canvas.drawColor(.init(value: 0xFF00FF00))
        canvas.restore()
        expectMatch(canvas.finish(), tolerance: hardEdgeTolerance)
    }

    @Test func roundedClipEdgeIsAntiAliasedInSkia() {
        // Skia anti-aliases rounded clips, so the corner pixels are partly covered: neither pure blue nor pure white.
        // The software backend clips without anti-aliasing, so only the interior is compared with it.
        var canvas = Canvas()
        canvas.save()
        canvas.clipRRect(RRect(rect: Rect(left: 20, top: 20, right: 60, bottom: 60), radius: 12))
        canvas.drawRect(Rect(left: 0, top: 0, right: 64, bottom: 64), rectPaint(.init(value: 0xFF0000FF)))
        canvas.restore()
        let picture = canvas.finish()
        let skia = render(SkiaBackend(), picture, width: 64, height: 64)
        let software = render(SoftwareBackend(), picture, width: 64, height: 64)

        // The corner arc passes near (23.5, 23.5). Pixel (23, 23) is partly inside the clip.
        let edge = (23 * 64 + 23) * 4
        let red = Int(skia.pixels[edge])
        #expect(red > 1 && red < 254, "rounded clip corner is not anti-aliased (red \(red))")

        // The centre of the clip is fully inside, so both backends paint it the same.
        let centre = (40 * 64 + 40) * 4
        #expect(Int(skia.pixels[centre]) == Int(software.pixels[centre]))
        #expect(Int(skia.pixels[centre + 2]) == Int(software.pixels[centre + 2]))
    }

    @Test func pathClipInteriorMatchesSoftware() {
        // Skia anti-aliases path clips; the software backend does not. The interior of the star is compared.
        var canvas = Canvas()
        var star = Path()
        star.moveTo(Offset(dx: 32, dy: 2))
        star.lineTo(Offset(dx: 40, dy: 30))
        star.lineTo(Offset(dx: 62, dy: 30))
        star.lineTo(Offset(dx: 44, dy: 44))
        star.lineTo(Offset(dx: 50, dy: 62))
        star.lineTo(Offset(dx: 32, dy: 50))
        star.lineTo(Offset(dx: 14, dy: 62))
        star.lineTo(Offset(dx: 20, dy: 44))
        star.lineTo(Offset(dx: 2, dy: 30))
        star.lineTo(Offset(dx: 24, dy: 30))
        star.close()
        star.fillRule = .evenOdd
        canvas.save()
        canvas.clipPath(star)
        canvas.drawColor(.init(value: 0xFFFF8000))
        canvas.restore()
        let picture = canvas.finish()
        let skia = render(SkiaBackend(), picture, width: 64, height: 64)
        let software = render(SoftwareBackend(), picture, width: 64, height: 64)
        // The centre of the star's body, well away from every edge.
        let centre = (34 * 64 + 32) * 4
        #expect(Int(skia.pixels[centre]) == Int(software.pixels[centre]))
        #expect(Int(skia.pixels[centre + 1]) == Int(software.pixels[centre + 1]))
    }

    @Test func linearGradientMatchesSoftware() {
        var paint = Paint(style: .fill)
        paint.shader = .linearGradient(
            from: Offset(dx: 4, dy: 0), to: Offset(dx: 60, dy: 0),
            colors: [.init(value: 0xFFFF0000), .init(value: 0xFF0000FF)],
            stops: [0, 1], tileMode: .clamp)
        var canvas = Canvas()
        canvas.drawRect(Rect(left: 4, top: 4, right: 60, bottom: 60), paint)
        expectMatch(canvas.finish(), tolerance: hardEdgeTolerance)
    }

    @Test func translucentLayerMatchesSoftware() {
        var canvas = Canvas()
        canvas.drawRect(Rect(left: 0, top: 0, right: 64, bottom: 32), rectPaint(.init(value: 0xFF204080)))
        canvas.saveLayer(LayerEffects(opacity: 0.5))
        canvas.drawRect(Rect(left: 16, top: 16, right: 48, bottom: 48), rectPaint(.init(value: 0xFFFF4000)))
        canvas.restore()
        expectMatch(canvas.finish(), tolerance: hardEdgeTolerance)
    }
}
#endif
