import Testing
@testable import AdigaGraphics
import AdigaFoundation

@Suite struct PictureCodecTests {
    /// A picture that uses every DrawCommand, every shader kind, both filter kinds and a path with both fill rules.
    private func richPicture() -> Picture {
        var path = Path()
        path.moveTo(Offset(dx: 1, dy: 2))
        path.lineTo(Offset(dx: 3, dy: 4))
        path.quadraticTo(control: Offset(dx: 5, dy: 6), to: Offset(dx: 7, dy: 8))
        path.cubicTo(control1: Offset(dx: 9, dy: 10), control2: Offset(dx: 11, dy: 12), to: Offset(dx: 13, dy: 14))
        path.close()
        path.fillRule = .evenOdd

        let linear = Shader.linearGradient(
            from: .zero, to: Offset(dx: 10, dy: 0), colors: [.black, .white], stops: [0, 1], tileMode: .mirror)
        var c = Canvas()
        c.save()
        c.translate(Offset(dx: 1.5, dy: -2.25))
        c.transform(.scale(2, 3))
        c.clipRect(.fromLTWH(0, 0, 10, 10))
        c.clipRRect(RRect(rect: .fromLTWH(0, 0, 20, 20), radius: 4))
        c.clipPath(path)
        c.drawColor(.white)
        c.drawRect(.fromLTWH(1, 1, 5, 5), Paint(
            color: .black, style: .stroke, strokeWidth: 2, strokeCap: .round, strokeJoin: .bevel,
            isAntiAlias: false, shader: linear))
        c.drawRRect(RRect(rect: .fromLTWH(0, 0, 9, 9), radius: 2), Paint(color: Color(value: 0x80FF_0000)))
        c.drawPath(path, Paint(color: .black, shader: .radialGradient(
            center: .zero, radius: 5, colors: [.white, .black], stops: [0, 1], tileMode: .repeated)))
        c.saveLayer(LayerEffects(
            opacity: 0.5, colorFilter: .grayscale,
            imageFilter: .blur(sigmaX: 1, sigmaY: 2), backdropFilter: .blur(sigmaX: 3, sigmaY: 3)))
        c.drawRect(.fromLTWH(0, 0, 1, 1), Paint(color: .black, shader: .sweepGradient(
            center: .zero, startAngle: 0, endAngle: .pi, colors: [.black, .white], stops: [0, 1])))
        c.restore()
        c.saveLayer(LayerEffects(colorFilter: .modulate(Color(value: 0xFF00_FF00))))
        c.restore()
        c.restore()
        return c.finish()
    }

    @Test func roundTripPreservesEveryCommand() throws {
        let picture = richPicture()
        let decoded = try PictureCodec.decode(PictureCodec.encode(picture))
        #expect(decoded == picture)
    }

    @Test func emptyPictureRoundTrips() throws {
        let empty = Picture(commands: [])
        #expect(try PictureCodec.decode(PictureCodec.encode(empty)) == empty)
    }

    @Test func rejectsBadMagic() {
        #expect(throws: PictureCodecError.badMagic) {
            try PictureCodec.decode([0, 0, 0, 0, 1, 0])
        }
    }

    @Test func rejectsUnsupportedVersion() {
        #expect(throws: PictureCodecError.unsupportedVersion(9)) {
            try PictureCodec.decode([0x41, 0x44, 0x50, 0x4C, 9, 0])
        }
    }

    @Test func rejectsUnknownCommandTag() {
        #expect(throws: PictureCodecError.badTag(99)) {
            try PictureCodec.decode([0x41, 0x44, 0x50, 0x4C, PictureCodec.version, 1, 99])
        }
    }

    @Test func rejectsTruncatedInput() {
        let bytes = PictureCodec.encode(richPicture())
        #expect(throws: PictureCodecError.self) {
            try PictureCodec.decode(Array(bytes.dropLast()))
        }
    }

    @Test func rejectsTrailingBytes() {
        let bytes = PictureCodec.encode(Picture(commands: [.save, .restore])) + [0]
        #expect(throws: PictureCodecError.trailingBytes) {
            try PictureCodec.decode(bytes)
        }
    }
}
