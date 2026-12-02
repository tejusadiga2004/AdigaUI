import Synchronization

/// An image that can be drawn or cached. Concrete types decide the storage.
public protocol ImageHandle: Sendable {
    var width: Int { get }
    var height: Int { get }
    /// Size of the pixel data in bytes; used by `ImageCache` for eviction.
    var byteCount: Int { get }
}

/// Decoded RGBA8 image held in memory.
public struct RasterImage: ImageHandle, Hashable, Sendable {
    public let width: Int
    public let height: Int
    /// `width * height * 4` bytes, RGBA8, straight alpha, row-major.
    public let rgba: [UInt8]

    public init(width: Int, height: Int, rgba: [UInt8]) {
        precondition(rgba.count == width * height * 4, "RGBA buffer size mismatch")
        self.width = width
        self.height = height
        self.rgba = rgba
    }

    public var byteCount: Int { rgba.count }
}

/// Why an encoded image could not be decoded.
public enum ImageDecodeError: Error, Equatable, Sendable {
    case unsupportedFormat(String)
    case truncated
}

/// Turns encoded bytes into an image. One factory per container format.
public protocol ImageFactory: Sendable {
    func decode(_ bytes: [UInt8]) throws -> RasterImage
}

/// Decoder for the raw container used by the golden-image tooling:
/// an 8-byte big-endian header (width, height) followed by RGBA8 pixels.
/// PNG and JPEG decoding are not part of M0.
public struct RawRGBAImageFactory: ImageFactory {
    public init() {}

    public func decode(_ bytes: [UInt8]) throws -> RasterImage {
        guard bytes.count >= 8 else { throw ImageDecodeError.truncated }
        let width = Int(bytes[0]) << 24 | Int(bytes[1]) << 16 | Int(bytes[2]) << 8 | Int(bytes[3])
        let height = Int(bytes[4]) << 24 | Int(bytes[5]) << 16 | Int(bytes[6]) << 8 | Int(bytes[7])
        let expected = width * height * 4
        guard bytes.count - 8 == expected else { throw ImageDecodeError.truncated }
        return RasterImage(width: width, height: height, rgba: Array(bytes[8...]))
    }
}

/// Thread-safe image cache with least-recently-used eviction by total byte count.
/// The most recently inserted image is always kept, even if it alone exceeds the limit.
public final class ImageCache: Sendable {
    private struct State {
        var entries: [String: RasterImage] = [:]
        var order: [String] = []
        var bytes = 0
    }

    private let state = Mutex<State>(State())
    public let byteLimit: Int

    public init(byteLimit: Int) {
        self.byteLimit = byteLimit
    }

    public var totalBytes: Int { state.withLock { $0.bytes } }

    public var count: Int { state.withLock { $0.entries.count } }

    public func image(forKey key: String) -> RasterImage? {
        state.withLock { s in
            guard let image = s.entries[key] else { return nil }
            s.order.removeAll { $0 == key }
            s.order.append(key)
            return image
        }
    }

    public func insert(_ image: RasterImage, forKey key: String) {
        state.withLock { s in
            if let old = s.entries[key] {
                s.bytes -= old.byteCount
                s.order.removeAll { $0 == key }
            }
            s.entries[key] = image
            s.order.append(key)
            s.bytes += image.byteCount
            while s.bytes > byteLimit, s.order.count > 1 {
                let victim = s.order.removeFirst()
                if let removed = s.entries.removeValue(forKey: victim) {
                    s.bytes -= removed.byteCount
                }
            }
        }
    }
}

/// How an image is repeated across its area (Flutter's ImageRepeat). Only the Skia backend tiles; the software backend
/// draws one tile.
public enum ImageRepeat: Hashable, Sendable {
    /// One copy, no tiling.
    case noRepeat
    /// Tiled across the area horizontally, with one row of tiles.
    case repeatX
    /// Tiled across the area vertically, with one column of tiles.
    case repeatY
    /// Tiled across the area in both directions.
    case repeatXY
}

/// How smoothly a stretched image is sampled. Only the Skia backend filters; the software backend is nearest-neighbour.
public enum ImageFilterQuality: Hashable, Sendable {
    /// Nearest-neighbour: sharp, blocky when enlarged. The default, and what the software backend draws.
    case nearest
    /// Bilinear filtering with mipmaps: smooth when reduced or enlarged a little.
    case linear
    /// Cubic (Mitchell) filtering: the smoothest result, at more cost.
    case high
}

extension ImageRepeat {
    /// True when the image tiles horizontally.
    public var repeatsX: Bool { self == .repeatX || self == .repeatXY }
    /// True when the image tiles vertically.
    public var repeatsY: Bool { self == .repeatY || self == .repeatXY }
}
