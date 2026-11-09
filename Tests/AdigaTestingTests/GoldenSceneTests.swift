import Testing
#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaTesting

/// Golden scenes for M0 exit criteria: "coloured rects → PNG".
/// Regenerate after an intentional rendering change with: ADIGA_UPDATE_GOLDENS=1 swift test
@Suite struct GoldenSceneTests {
    private func assertGolden(
        _ framebuffer: Framebuffer,
        _ name: String,
        tolerance: GoldenTolerance = GoldenTolerance(),
        file: String = #filePath
    ) {
        let directory = URL(fileURLWithPath: file)
            .deletingLastPathComponent()
            .appendingPathComponent("Goldens")
            .path
        do {
            switch try Golden.check(framebuffer, name: name, directory: directory, tolerance: tolerance) {
            case .matched, .updated:
                break
            case .missing(let actual):
                Issue.record("No golden for '\(name)' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
            case .mismatched(let expected, let actual, let ratio):
                Issue.record("Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ. See Goldens/_failures/\(name).png and .diff.png")
            }
        } catch {
            Issue.record("Golden check for '\(name)' threw: \(error)")
        }
    }

    @Test func colouredRects() {
        var canvas = Canvas()
        canvas.drawRect(.fromLTWH(10, 10, 40, 30), Paint(color: Color(value: 0xFFE5_3935)))
        canvas.drawRect(.fromLTWH(60, 10, 40, 30), Paint(color: Color(value: 0xFF1E_88E5)))
        canvas.drawRect(.fromLTWH(10, 50, 90, 30), Paint(color: Color(value: 0x8043_A047)))
        let host = HeadlessHost(width: 120, height: 96)
        assertGolden(host.renderFrame(canvas.finish()), "coloured_rects")
    }

    @Test func roundedShapesAndStrokes() {
        var canvas = Canvas()
        canvas.drawRRect(
            RRect(rect: .fromLTWH(10, 10, 60, 40), radius: 12),
            Paint(color: Color(value: 0xFF37_474F)))
        canvas.drawRect(
            .fromLTWH(10, 10, 60, 40),
            Paint(color: Color(value: 0xFFFF_B300), style: .stroke, strokeWidth: 3))
        var circle = Path()
        circle.addOval(.fromLTWH(98, 18, 44, 44))
        canvas.drawPath(circle, Paint(color: Color(value: 0xFF8E_24AA)))
        canvas.drawLine(from: Offset(dx: 10, dy: 80), to: Offset(dx: 150, dy: 90),
                        Paint(color: Color(value: 0xFF00_897B), style: .stroke, strokeWidth: 6, strokeCap: .round))
        let host = HeadlessHost(width: 160, height: 100)
        assertGolden(host.renderFrame(canvas.finish()), "rounded_shapes_and_strokes")
    }

    @Test func clipAndTranslate() {
        var canvas = Canvas()
        canvas.save()
        canvas.translate(Offset(dx: 20, dy: 20))
        canvas.clipRect(.fromLTWH(0, 0, 50, 50))
        canvas.drawRect(.fromLTWH(-10, -10, 100, 100), Paint(color: Color(value: 0xFF5E_35B1)))
        canvas.restore()
        canvas.drawRect(.fromLTWH(5, 5, 10, 10), Paint(color: Color(value: 0xFFFF_5722)))
        let host = HeadlessHost(width: 100, height: 100)
        assertGolden(host.renderFrame(canvas.finish()), "clip_and_translate")
    }

    @Test func layerTree() {
        var tile = Canvas()
        tile.drawRect(.fromLTWH(0, 0, 24, 24), Paint(color: Color(value: 0xFF00_695C)))
        tile.drawRect(.fromLTWH(6, 6, 12, 12), Paint(color: Color(value: 0xFFFF_EB3B)))
        let tilePicture = tile.finish()
        let layer = Layer.offset(Offset(dx: 4, dy: 4), [
            .picture(tilePicture),
            .offset(Offset(dx: 30, dy: 0), [.clip(.fromLTWH(0, 0, 20, 20), [.picture(tilePicture)])]),
        ])
        let host = HeadlessHost(width: 80, height: 40)
        assertGolden(host.renderFrame(layer), "layer_tree")
    }
}
