import AdigaRenderer

/// Minimal PNG encoder (RGBA8, stored/uncompressed deflate blocks). No external dependencies, so it runs on every desktop host.
public enum PNGEncoder {
    public static func encode(_ framebuffer: Framebuffer) -> [UInt8] {
        let width = framebuffer.width
        let height = framebuffer.height
        let pixels = framebuffer.pixels

        // Scanlines, each prefixed with filter type 0 (None).
        var raw: [UInt8] = []
        raw.reserveCapacity((width * 4 + 1) * height)
        for y in 0..<height {
            raw.append(0)
            raw.append(contentsOf: pixels[(y * width * 4)..<((y + 1) * width * 4)])
        }

        var zlib: [UInt8] = [0x78, 0x01]
        var offset = 0
        repeat {
            let length = Swift.min(65_535, raw.count - offset)
            let isFinal = offset + length >= raw.count
            zlib.append(isFinal ? 1 : 0)
            zlib.append(UInt8(length & 0xFF))
            zlib.append(UInt8(length >> 8))
            let inverse = ~length & 0xFFFF
            zlib.append(UInt8(inverse & 0xFF))
            zlib.append(UInt8(inverse >> 8))
            zlib.append(contentsOf: raw[offset..<(offset + length)])
            offset += length
        } while offset < raw.count
        appendBigEndian(adler32(raw), to: &zlib)

        var header: [UInt8] = []
        appendBigEndian(UInt32(width), to: &header)
        appendBigEndian(UInt32(height), to: &header)
        header += [8, 6, 0, 0, 0]  // bit depth 8, color type 6 (RGBA), deflate, adaptive filter method, no interlace

        var png: [UInt8] = [137, 80, 78, 71, 13, 10, 26, 10]
        png += chunk(type: "IHDR", data: header)
        png += chunk(type: "IDAT", data: zlib)
        png += chunk(type: "IEND", data: [])
        return png
    }

    private static func chunk(type: String, data: [UInt8]) -> [UInt8] {
        var out: [UInt8] = []
        appendBigEndian(UInt32(data.count), to: &out)
        let typeBytes = Array(type.utf8)
        out += typeBytes
        out += data
        appendBigEndian(crc32(typeBytes + data), to: &out)
        return out
    }

    private static func appendBigEndian(_ value: UInt32, to bytes: inout [UInt8]) {
        bytes.append(UInt8(value >> 24))
        bytes.append(UInt8((value >> 16) & 0xFF))
        bytes.append(UInt8((value >> 8) & 0xFF))
        bytes.append(UInt8(value & 0xFF))
    }

    private static let crcTable: [UInt32] = (0..<256).map { n -> UInt32 in
        var c = UInt32(n)
        for _ in 0..<8 {
            c = (c & 1) != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1
        }
        return c
    }

    private static func crc32(_ bytes: [UInt8]) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes {
            crc = crcTable[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
        }
        return crc ^ 0xFFFF_FFFF
    }

    private static func adler32(_ bytes: [UInt8]) -> UInt32 {
        var a: UInt32 = 1
        var b: UInt32 = 0
        for byte in bytes {
            a = (a + UInt32(byte)) % 65_521
            b = (b + a) % 65_521
        }
        return (b << 16) | a
    }
}
