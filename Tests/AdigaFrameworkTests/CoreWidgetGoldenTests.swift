import Testing
#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting

@testable import AdigaFramework

/// Surface that ignores presented frames. The golden reads the framebuffer returned by `pumpFrame()`.
private final class GoldenSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// Paints a rectangle outline around the whole box, so the box edges are visible in the golden.
private struct OutlinePainter: CustomPainter {
    let color: Color

    func paint(_ canvas: inout Canvas, size: Size) {
        canvas.drawRect(
            .fromLTWH(0, 0, size.width, size.height),
            Paint(color: color, style: .stroke, strokeWidth: 3))
    }

    func shouldRepaint(_ oldPainter: any CustomPainter) -> Bool { true }
}

private let red = Color(value: 0xFFE5_3935)
private let green = Color(value: 0xFF43_A047)
private let blue = Color(value: 0xFF1E_88E5)
private let amber = Color(value: 0xFFFF_B300)
private let grey = Color(value: 0xFFCF_D8DC)

/// 2 x 2 checker: red and blue on top, green and amber below.
private let checker = RasterImage(
    width: 2, height: 2,
    rgba: [
        255, 0, 0, 255,
        0, 0, 255, 255,
        0, 255, 0, 255,
        255, 179, 0, 255,
    ])

/// Mounts `app` in a `width` x `height` surface, runs one frame, and returns what was painted.
@MainActor
private func renderApp(_ app: any Widget, width: Int, height: Int) -> Framebuffer {
    let runtime = runApp(
        app,
        host: HeadlessPlatform(),
        surface: GoldenSurface(width: width, height: height),
        backend: SoftwareBackend())
    guard let framebuffer = runtime.pumpFrame() else {
        preconditionFailure("the first frame must present a framebuffer")
    }
    return framebuffer
}

/// Compares `framebuffer` with `Goldens/<name>.rgba` beside this file. Regenerate with `ADIGA_UPDATE_GOLDENS=1`.
private func assertGolden(_ framebuffer: Framebuffer, _ name: String, file: String = #filePath) {
    let directory = URL(fileURLWithPath: file)
        .deletingLastPathComponent()
        .appendingPathComponent("Goldens")
        .path
    do {
        switch try Golden.check(framebuffer, name: name, directory: directory, tolerance: GoldenTolerance()) {
        case .matched, .updated:
            break
        case .missing(let actual):
            Issue.record("No golden for '\(name)' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
        case .mismatched(let expected, let actual, let ratio):
            Issue.record(
                "Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ. See Goldens/_failures/\(name).png and .diff.png"
            )
        }
    } catch {
        Issue.record("Golden check for '\(name)' threw: \(error)")
    }
}

@Suite @MainActor struct CoreWidgetGoldenTests {
    // MARK: Layout widgets (E9-S1)

    @Test func paddingSizedBoxAndCenter() {
        let app = Center(
            child: Container(
                padding: EdgeInsets(top: 8, left: 8, bottom: 8, right: 8),
                color: blue,
                child: SizedBox(width: 40, height: 20, child: ColoredBox(color: red))
            ))
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_layout_padding_center")
    }

    @Test func flexExpandedAndSpacer() {
        let app = SizedBox(
            width: 120, height: 80,
            child: Column(children: [
                // A ColoredBox without a child takes the smallest size its constraints allow, so each one sits
                // in a SizedBox that fixes its height.
                SizedBox(
                    height: 30,
                    child: Row(children: [
                        Expanded(child: SizedBox(height: 30, child: ColoredBox(color: red))),
                        SizedBox(width: 20, height: 30, child: ColoredBox(color: green)),
                        Spacer(),
                        SizedBox(width: 20, height: 30, child: ColoredBox(color: blue)),
                    ])),
                SizedBox(
                    height: 40,
                    child: Row(children: [
                        Expanded(flex: 2, child: SizedBox(height: 40, child: ColoredBox(color: amber))),
                        Expanded(child: SizedBox(height: 40, child: ColoredBox(color: grey))),
                    ])),
            ]))
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_layout_flex_expanded")
    }

    @Test func stackAndPositioned() {
        let app = SizedBox(
            width: 120, height: 80,
            child: Stack(children: [
                SizedBox(width: 120, height: 80, child: ColoredBox(color: grey)),
                Positioned(left: 10, top: 10, width: 30, height: 30, child: ColoredBox(color: red)),
                Positioned(right: 10, bottom: 10, width: 30, height: 30, child: ColoredBox(color: green)),
            ]))
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_layout_stack_positioned")
    }

    @Test func wrapFlowsToNextRun() {
        let app = SizedBox(
            width: 120, height: 80,
            child: Wrap(
                spacing: 4, runSpacing: 4,
                children: [
                    SizedBox(width: 40, height: 20, child: ColoredBox(color: red)),
                    SizedBox(width: 40, height: 20, child: ColoredBox(color: green)),
                    SizedBox(width: 40, height: 20, child: ColoredBox(color: blue)),
                    SizedBox(width: 40, height: 20, child: ColoredBox(color: amber)),
                ]))
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_layout_wrap")
    }

    @Test func aspectRatioAndFittedBox() {
        let app = Row(children: [
            // Only the width is fixed, so the ratio sets the height to 30. The child gets that size as tight constraints.
            SizedBox(
                width: 60,
                child: AspectRatio(aspectRatio: 2, child: ColoredBox(color: red))),
            SizedBox(
                width: 60, height: 80,
                child: FittedBox(fit: .contain, child: SizedBox(width: 40, height: 20, child: ColoredBox(color: blue)))),
        ])
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_layout_aspect_fitted")
    }

    // MARK: Painting widgets (E9-S2)

    @Test func decoratedBoxFillAndBorder() {
        let app = SizedBox(
            width: 120, height: 80,
            child: Center(
                child: SizedBox(
                    width: 80, height: 50,
                    child: DecoratedBox(
                        color: blue, cornerRadius: 12, borderWidth: 4, borderColor: red,
                        child: SizedBox(width: 80, height: 50)))))
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_painting_decorated_box")
    }

    @Test func clipRectRRectAndPath() {
        var circle = Path()
        circle.addOval(.fromLTWH(0, 0, 40, 40))
        let app = Row(children: [
            SizedBox(
                width: 40, height: 40,
                child: ClipRRect(radius: 10, child: SizedBox(width: 80, height: 80, child: ColoredBox(color: green)))),
            SizedBox(
                width: 40, height: 40,
                child: ClipRect(child: SizedBox(width: 80, height: 80, child: ColoredBox(color: blue)))),
            SizedBox(
                width: 40, height: 40,
                child: ClipPath(path: circle, child: SizedBox(width: 80, height: 80, child: ColoredBox(color: amber)))),
        ])
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_painting_clips")
    }

    @Test func opacityTransformAndCustomPaint() {
        let app = Row(children: [
            SizedBox(width: 40, height: 40, child: Opacity(opacity: 0.4, child: ColoredBox(color: red))),
            SizedBox(
                width: 40, height: 40,
                child: Transform(matrix: Matrix4.rotationZ(0.3), child: ColoredBox(color: blue))),
            SizedBox(
                width: 40, height: 40,
                child: CustomPaint(painter: OutlinePainter(color: green), child: SizedBox(width: 40, height: 40))),
        ])
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_painting_opacity_transform_custom")
    }

    // MARK: Image widget (E9-S2-T3)

    @Test func imageWidgetFitsItsBox() {
        let app = Row(children: [
            SizedBox(width: 60, height: 80, child: Image(image: checker, fit: .contain)),
            SizedBox(width: 60, height: 80, child: Image(image: checker, fit: .cover)),
        ])
        assertGolden(renderApp(app, width: 120, height: 80), "widgets_painting_image")
    }

    @Test func imageWidgetPaintsEachQuadrantOfTheImage() {
        let app = SizedBox(width: 4, height: 2, child: Image(image: checker, fit: .fill))
        let framebuffer = renderApp(app, width: 4, height: 2)
        #expect(framebuffer.color(x: 0, y: 0) == Color(value: 0xFFFF_0000))
        #expect(framebuffer.color(x: 3, y: 0) == Color(value: 0xFF00_00FF))
        #expect(framebuffer.color(x: 0, y: 1) == Color(value: 0xFF00_FF00))
        #expect(framebuffer.color(x: 3, y: 1) == Color(value: 0xFFFF_B300))
    }
}
