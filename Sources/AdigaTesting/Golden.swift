#if canImport(Darwin)
import Foundation
#else
import FoundationEssentials
#endif
import AdigaRenderer

public enum GoldenResult: Equatable, Sendable {
    /// Within tolerance of the stored golden.
    case matched
    /// Golden files were (re)written because `ADIGA_UPDATE_GOLDENS=1`.
    case updated
    /// No golden exists yet. The rendered image was written under `_failures/`.
    case missing(actual: String)
    /// Outside tolerance. `badPixelRatio` is the fraction of pixels whose worst channel differs by more than the tolerance.
    /// The actual image and a diff image were written under `_failures/`.
    case mismatched(expected: String, actual: String, badPixelRatio: Double)
}

/// How far a rendered image may stray from its golden before the check fails.
public struct GoldenTolerance: Hashable, Sendable {
    /// Largest per-channel difference (0...255) still counted as the same pixel.
    public var maxChannelDelta: Int
    /// Largest fraction of differing pixels still counted as a match.
    public var maxBadPixelRatio: Double

    public init(maxChannelDelta: Int = 0, maxBadPixelRatio: Double = 0) {
        self.maxChannelDelta = maxChannelDelta
        self.maxBadPixelRatio = maxBadPixelRatio
    }

    /// Default for cross-platform goldens: absorbs rounding differences, rejects real changes.
    public static let crossPlatform = GoldenTolerance(maxChannelDelta: 2, maxBadPixelRatio: 0.001)
}

/// Golden-image checks. Each golden is a `<name>.rgba` file: an 8-byte big-endian header (width, height)
/// followed by RGBA8 pixels. A `<name>.png` sits beside it for human review.
/// Set `ADIGA_UPDATE_GOLDENS=1` to rewrite goldens from the current renderer.
public enum Golden {
    public static let updateEnvironmentVariable = "ADIGA_UPDATE_GOLDENS"

    /// 64-bit FNV-1a over dimensions and pixels. Used for readable identifiers in messages.
    public static func fingerprint(_ framebuffer: Framebuffer) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        func mix(_ byte: UInt8) {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        for value in [framebuffer.width, framebuffer.height] {
            for shift in stride(from: 0, to: 32, by: 8) {
                mix(UInt8((value >> shift) & 0xFF))
            }
        }
        for byte in framebuffer.pixels {
            mix(byte)
        }
        let hex = String(hash, radix: 16)
        return String(repeating: "0", count: 16 - hex.count) + hex
    }

    public static func encodeRaw(_ framebuffer: Framebuffer) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(8 + framebuffer.pixels.count)
        for value in [framebuffer.width, framebuffer.height] {
            let v = UInt32(value)
            out += [UInt8(v >> 24), UInt8((v >> 16) & 0xFF), UInt8((v >> 8) & 0xFF), UInt8(v & 0xFF)]
        }
        out += framebuffer.pixels
        return out
    }

    public static func decodeRaw(_ bytes: [UInt8]) throws -> Framebuffer {
        guard bytes.count >= 8 else { throw GoldenError.malformed("header") }
        let width = Int(bytes[0]) << 24 | Int(bytes[1]) << 16 | Int(bytes[2]) << 8 | Int(bytes[3])
        let height = Int(bytes[4]) << 24 | Int(bytes[5]) << 16 | Int(bytes[6]) << 8 | Int(bytes[7])
        guard bytes.count - 8 == width * height * 4 else { throw GoldenError.malformed("pixel count") }
        return Framebuffer(width: width, height: height, pixels: Array(bytes[8...]))
    }

    public enum GoldenError: Error, Equatable {
        case malformed(String)
    }

    public static func check(
        _ framebuffer: Framebuffer,
        name: String,
        directory: String,
        tolerance: GoldenTolerance = GoldenTolerance()
    ) throws -> GoldenResult {
        let fm = FileManager.default
        let actual = fingerprint(framebuffer)
        let rawPath = directory + "/" + name + ".rgba"
        let pngPath = directory + "/" + name + ".png"

        if ProcessInfo.processInfo.environment[updateEnvironmentVariable] == "1" {
            try fm.createDirectory(atPath: directory, withIntermediateDirectories: true)
            try Data(encodeRaw(framebuffer)).write(to: URL(fileURLWithPath: rawPath))
            try Data(PNGEncoder.encode(framebuffer)).write(to: URL(fileURLWithPath: pngPath))
            return .updated
        }

        guard let data = fm.contents(atPath: rawPath) else {
            try writeFailure(framebuffer, name: name, directory: directory, diff: nil)
            return .missing(actual: actual)
        }
        let expected = try decodeRaw([UInt8](data))

        guard expected.width == framebuffer.width, expected.height == framebuffer.height else {
            try writeFailure(framebuffer, name: name, directory: directory, diff: nil)
            return .mismatched(expected: fingerprint(expected), actual: actual, badPixelRatio: 1)
        }

        let total = framebuffer.width * framebuffer.height
        var bad = [Bool](repeating: false, count: total)
        var badCount = 0
        for p in 0..<total {
            let i = p * 4
            var worst = 0
            for c in 0..<4 {
                worst = Swift.max(worst, Swift.abs(Int(expected.pixels[i + c]) - Int(framebuffer.pixels[i + c])))
            }
            if worst > tolerance.maxChannelDelta {
                bad[p] = true
                badCount += 1
            }
        }
        let ratio = total == 0 ? 0 : Double(badCount) / Double(total)
        if ratio <= tolerance.maxBadPixelRatio {
            return .matched
        }
        try writeFailure(framebuffer, name: name, directory: directory, diff: (expected, bad))
        return .mismatched(expected: fingerprint(expected), actual: actual, badPixelRatio: ratio)
    }

    private static func writeFailure(
        _ framebuffer: Framebuffer,
        name: String,
        directory: String,
        diff: (expected: Framebuffer, bad: [Bool])?
    ) throws {
        let dir = directory + "/_failures"
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try Data(PNGEncoder.encode(framebuffer)).write(to: URL(fileURLWithPath: dir + "/" + name + ".png"))
        guard let diff else { return }
        // Diff image: differing pixels in opaque red, everything else dimmed.
        var image = Framebuffer(width: framebuffer.width, height: framebuffer.height)
        for p in 0..<(framebuffer.width * framebuffer.height) {
            let i = p * 4
            if diff.bad[p] {
                image.write(index: i, red: 255, green: 0, blue: 0, alpha: 255)
            } else {
                image.write(index: i, red: framebuffer.pixels[i] / 3, green: framebuffer.pixels[i + 1] / 3,
                            blue: framebuffer.pixels[i + 2] / 3, alpha: 255)
            }
        }
        try Data(PNGEncoder.encode(image)).write(to: URL(fileURLWithPath: dir + "/" + name + ".diff.png"))
    }
}
