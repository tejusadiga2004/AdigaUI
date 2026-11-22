import AdigaFoundation
import AdigaGraphics
import Testing

private let shadowColor = Color(value: 0x8000_00FF)

private func squarePath() -> Path {
    var path = Path()
    path.addRect(.fromLTWH(0, 0, 10, 10))
    return path
}

@Suite struct DrawShadowCommandTests {
    @Test func boundsIncludeOffsetAndBlurMargin() {
        // Sigma is blurRadius / 2 = 2, so the blur reaches 3 * 2 = 6 past the offset square.
        var canvas = Canvas()
        canvas.drawShadow(squarePath(), Shadow(color: shadowColor, offset: Offset(dx: 5, dy: 2), blurRadius: 4))
        #expect(canvas.finish().bounds == Rect.fromLTWH(-1, -4, 22, 22))
    }

    @Test func boundsFollowTheCurrentTransform() {
        var canvas = Canvas()
        canvas.translate(Offset(dx: 10, dy: 10))
        canvas.drawShadow(squarePath(), Shadow(color: shadowColor, offset: Offset(dx: 5, dy: 2), blurRadius: 4))
        #expect(canvas.finish().bounds == Rect.fromLTWH(9, 6, 22, 22))
    }

    @Test func zeroBlurHasNoMargin() {
        var canvas = Canvas()
        canvas.drawShadow(squarePath(), Shadow(color: shadowColor, offset: Offset(dx: 2, dy: 0), blurRadius: 0))
        #expect(canvas.finish().bounds == Rect.fromLTWH(2, 0, 10, 10))
    }

    @Test func roundTripsThroughTheCodec() throws {
        var canvas = Canvas()
        canvas.drawShadow(squarePath(), Shadow(color: shadowColor, offset: Offset(dx: 1.5, dy: -2.25), blurRadius: 3.5))
        let picture = canvas.finish()
        #expect(try PictureCodec.decode(PictureCodec.encode(picture)) == picture)
    }

    @Test func rejectsTruncatedShadowRecord() {
        var canvas = Canvas()
        canvas.drawShadow(squarePath(), Shadow(color: shadowColor, offset: Offset(dx: 1, dy: 1), blurRadius: 2))
        let bytes = PictureCodec.encode(canvas.finish())
        // The blurRadius double is the last field, so dropping any of its bytes must fail.
        let truncated = Array(bytes.dropLast(3))
        #expect(throws: PictureCodecError.truncated) {
            try PictureCodec.decode(truncated)
        }
    }
}
