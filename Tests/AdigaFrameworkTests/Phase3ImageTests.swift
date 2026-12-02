import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// Image repeat and filter quality (core widget plan, Phase 3: P3-8). These tests check what is recorded. The Skia
/// output itself is checked on a machine that can build the Skia shim.
@MainActor
@Suite struct Phase3ImageTests {
    private let picture = RasterImage(width: 2, height: 2, rgba: [UInt8](repeating: 255, count: 16))

    private func commands(_ box: RenderBox, _ constraints: BoxConstraints) -> [DrawCommand] {
        let (owner, recorded) = coreFrame(box, constraints)
        _ = owner
        return recorded?.commands ?? []
    }

    @Test func defaultImageIsStillDrawnWithoutTiling() {
        let box = RenderImage(image: picture, fit: .fill)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        #expect(drawn.contains(.drawImage(picture, Rect.fromLTWH(0, 0, 50, 30))))
        #expect(!drawn.contains { command in
            if case .drawImageTiled = command { return true }
            return false
        })
    }

    @Test func repeatXTilesOneRowAcrossTheBox() {
        let box = RenderImage(image: picture, fit: .fill, repeatMode: .repeatX)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        #expect(
            drawn.contains(
                .drawImageTiled(
                    picture, tile: Rect.fromLTWH(0, 0, 50, 30), area: Rect.fromLTWH(0, 0, 50, 30),
                    repetition: .repeatX, quality: .nearest)))
    }

    @Test func repeatXYUsesTheWholeBoxAsTheArea() {
        let box = RenderImage(image: picture, fit: .none, repeatMode: .repeatXY)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        let area = drawn.compactMap { command -> Rect? in
            if case .drawImageTiled(_, _, let area, _, _) = command { return area }
            return nil
        }
        #expect(area == [Rect.fromLTWH(0, 0, 50, 30)])
    }

    @Test func filterQualityAloneUsesTheTiledCommand() {
        let box = RenderImage(image: picture, fit: .fill, filterQuality: .high)
        let drawn = commands(box, .tightFor(width: 50, height: 30))

        #expect(
            drawn.contains(
                .drawImageTiled(
                    picture, tile: Rect.fromLTWH(0, 0, 50, 30), area: Rect.fromLTWH(0, 0, 50, 30),
                    repetition: .noRepeat, quality: .high)))
    }

    @Test func tiledCommandRoundTripsThroughThePictureCodec() throws {
        let recorded = Picture(commands: [
            .drawImageTiled(
                picture, tile: Rect.fromLTWH(1, 2, 3, 4), area: Rect.fromLTWH(0, 0, 10, 10),
                repetition: .repeatXY, quality: .linear)
        ])
        let decoded = try PictureCodec.decode(PictureCodec.encode(recorded))

        #expect(decoded == recorded)
    }
}
