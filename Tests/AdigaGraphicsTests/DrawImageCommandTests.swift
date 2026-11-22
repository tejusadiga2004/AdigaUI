import Testing

import AdigaFoundation
import AdigaGraphics

private let image = RasterImage(width: 2, height: 2, rgba: [UInt8](repeating: 128, count: 16))

@Suite struct DrawImageCommandTests {
    @Test func boundsFollowTheCurrentTransform() {
        var canvas = Canvas()
        canvas.translate(Offset(dx: 10, dy: 20))
        canvas.drawImage(image, in: .fromLTWH(0, 0, 30, 40))
        #expect(canvas.finish().bounds == Rect.fromLTWH(10, 20, 30, 40))
    }

    @Test func roundTripsThroughTheCodec() throws {
        var canvas = Canvas()
        canvas.drawImage(image, in: .fromLTWH(1, 2, 3, 4))
        let picture = canvas.finish()
        #expect(try PictureCodec.decode(PictureCodec.encode(picture)) == picture)
    }

    @Test func rejectsTruncatedPixels() {
        var canvas = Canvas()
        canvas.drawImage(image, in: .fromLTWH(0, 0, 1, 1))
        let bytes = PictureCodec.encode(canvas.finish())
        // Drop the last pixel bytes and the trailing rectangle, so the declared pixel count cannot be satisfied.
        let truncated = Array(bytes.dropLast(40))
        #expect(throws: PictureCodecError.self) {
            try PictureCodec.decode(truncated)
        }
    }

    @Test func rejectsDimensionsThatOverflow() {
        // Header, one command, tag 12, then width 2^63 and height 2^63 as varints.
        let huge: [UInt8] = [0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x80, 0x01]
        let bytes: [UInt8] = [0x41, 0x44, 0x50, 0x4C, 1, 1, 12] + huge + huge
        #expect(throws: PictureCodecError.self) {
            try PictureCodec.decode(bytes)
        }
    }
}
