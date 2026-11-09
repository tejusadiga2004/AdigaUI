import Testing
import AdigaFoundation
import AdigaGraphics
import AdigaRenderer
import AdigaTesting

@Suite struct PNGEncoderTests {
    @Test func structureAndDimensions() {
        let fb = Framebuffer(width: 3, height: 2, fill: .white)
        let png = PNGEncoder.encode(fb)

        #expect(Array(png.prefix(8)) == [137, 80, 78, 71, 13, 10, 26, 10])
        // IHDR data starts at byte 16: width then height, big-endian.
        #expect(Array(png[16..<20]) == [0, 0, 0, 3])
        #expect(Array(png[20..<24]) == [0, 0, 0, 2])
        // The file ends with the IEND chunk: length 0, type, and its well-known CRC.
        #expect(Array(png.suffix(12)) == [0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130])
    }
}

@Suite struct HeadlessHostTests {
    @Test func frameUsesBackgroundColor() {
        let host = HeadlessHost(width: 4, height: 4, background: .black)
        let frame = host.renderFrame(Picture(commands: []))
        #expect(frame.color(x: 0, y: 0) == .black)
        #expect(frame.width == 4)
    }
}
