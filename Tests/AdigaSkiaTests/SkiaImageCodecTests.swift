#if os(macOS) || os(Windows)
import Testing

import AdigaGraphics
@testable import AdigaSkia

/// 2 x 1 PNG (RGBA8, opaque): red then blue. 71 bytes, generated with python3 (zlib, struct, standard chunk CRCs).
private let twoByOnePNG: [UInt8] = [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0xF4, 0x22, 0x7F,
    0x8A, 0x00, 0x00, 0x00, 0x0E, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
    0x42, 0xFF, 0x01, 0x0F, 0xF9, 0x03, 0xFD, 0x85, 0x11, 0x99, 0x76, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]

@Suite struct SkiaImageCodecTests {
    @Test func decodesTwoByOnePNGRedThenBlue() throws {
        let image = try #require(SkiaImageCodec.decode(twoByOnePNG))

        #expect(image.width == 2)
        #expect(image.height == 1)
        let expected: [UInt8] = [255, 0, 0, 255, 0, 0, 255, 255]
        #expect(image.rgba == expected)
    }

    @Test func garbageBytesReturnNil() {
        let garbage: [UInt8] = Array("this is not an image at all".utf8)

        #expect(SkiaImageCodec.decode(garbage) == nil)
    }

    /// The first 35 bytes keep the signature and IHDR but cut the IDAT chunk short. Expected result: nil.
    @Test func truncatedPNGReturnsNil() {
        let truncated = Array(twoByOnePNG.prefix(35))

        #expect(SkiaImageCodec.decode(truncated) == nil)
    }

    @Test func emptyArrayReturnsNil() {
        #expect(SkiaImageCodec.decode([]) == nil)
    }
}
#endif
