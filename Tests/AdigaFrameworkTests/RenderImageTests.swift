import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaSoftware
import Testing

@testable import AdigaFramework

/// 2 x 1 image: red then blue.
private let twoByOne = RasterImage(
    width: 2, height: 1,
    rgba: [
        255, 0, 0, 255,
        0, 0, 255, 255,
    ])

private let fiftyByFifty = BoxConstraints.tight(Size(width: 50, height: 50))

/// Lays out `box` under `constraints` and returns it, so the test can read `size`.
@MainActor
private func laidOut(_ box: RenderImage, _ constraints: BoxConstraints) -> RenderImage {
    box.layout(constraints, parentUsesSize: true)
    return box
}

@Suite @MainActor struct RenderImageTests {
    @Test func takesTheImageSizeWhenUnconstrained() {
        let box = laidOut(RenderImage(image: twoByOne), BoxConstraints(maxWidth: 100, maxHeight: 100))
        #expect(box.size == Size(width: 2, height: 1))
    }

    @Test func clampsToTheConstraints() {
        let box = laidOut(RenderImage(image: twoByOne), BoxConstraints(maxWidth: 1, maxHeight: 100))
        #expect(box.size == Size(width: 1, height: 1))
    }

    @Test func containScalesUniformlyAndCenters() {
        let box = laidOut(RenderImage(image: twoByOne, fit: .contain), fiftyByFifty)
        // 2 x 1 scaled by 25 to 50 x 25, centered vertically.
        #expect(box.destinationRect() == Rect.fromLTWH(0, 12.5, 50, 25))
    }

    @Test func fillStretchesToTheBox() {
        let box = laidOut(RenderImage(image: twoByOne, fit: .fill), fiftyByFifty)
        #expect(box.destinationRect() == Rect.fromLTWH(0, 0, 50, 50))
    }

    @Test func coverExtendsPastTheBox() {
        let box = laidOut(RenderImage(image: twoByOne, fit: .cover), fiftyByFifty)
        // 2 x 1 scaled by 50 to 100 x 50, centered horizontally, so it runs past the 50-point box on both sides.
        #expect(box.destinationRect() == Rect.fromLTWH(-25, 0, 100, 50))
    }

    @Test func paintRecordsADrawImageOverTheDestination() {
        let box = laidOut(RenderImage(image: twoByOne), fiftyByFifty)
        var canvas = Canvas()
        box.paint(into: &canvas, offset: Offset(dx: 10, dy: 0))
        let picture = canvas.finish()
        #expect(picture.commands.contains(.drawImage(twoByOne, Rect.fromLTWH(10, 12.5, 50, 25))))
    }

    @Test func softwareBackendDrawsEachPixelOfTheImage() {
        var canvas = Canvas()
        canvas.drawImage(twoByOne, in: .fromLTWH(0, 0, 4, 1))
        var framebuffer = Framebuffer(width: 4, height: 1, fill: .transparent)
        SoftwareBackend().render(canvas.finish(), into: &framebuffer)

        #expect(framebuffer.color(x: 0, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 1, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 2, y: 0) == Color(value: 0xFF00_00FF))
        #expect(framebuffer.color(x: 3, y: 0) == Color(value: 0xFF00_00FF))
    }

    @Test func softwareBackendRespectsTheClip() {
        var canvas = Canvas()
        canvas.clipRect(.fromLTWH(0, 0, 2, 1))
        canvas.drawImage(twoByOne, in: .fromLTWH(0, 0, 4, 1))
        var framebuffer = Framebuffer(width: 4, height: 1, fill: .transparent)
        SoftwareBackend().render(canvas.finish(), into: &framebuffer)

        #expect(framebuffer.color(x: 1, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 2, y: 0).opacity == 0)
    }
}
