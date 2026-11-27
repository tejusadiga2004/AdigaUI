import AdigaFoundation
import AdigaGraphics

/// RGBA8 pixel buffer, straight (non-premultiplied) alpha, row-major, origin at top-left.
public struct Framebuffer: Hashable, Sendable {
    public let width: Int
    public let height: Int
    /// `width * height * 4` bytes: R, G, B, A per pixel.
    public private(set) var pixels: [UInt8]

    public init(width: Int, height: Int, fill: Color = .transparent) {
        precondition(width >= 0 && height >= 0, "Framebuffer size must be non-negative")
        self.width = width
        self.height = height
        pixels = [UInt8](repeating: 0, count: width * height * 4)
        if fill != .transparent {
            for i in stride(from: 0, to: pixels.count, by: 4) {
                pixels[i] = fill.red
                pixels[i + 1] = fill.green
                pixels[i + 2] = fill.blue
                pixels[i + 3] = fill.alpha
            }
        }
    }

    /// - Precondition: `pixels.count == width * height * 4`.
    public init(width: Int, height: Int, pixels: [UInt8]) {
        precondition(pixels.count == width * height * 4, "pixel buffer size mismatch")
        self.width = width
        self.height = height
        self.pixels = pixels
    }

    /// Full-surface rectangle in device pixels.
    public var bounds: Rect {
        Rect(left: 0, top: 0, right: Double(width), bottom: Double(height))
    }

    public func color(x: Int, y: Int) -> Color {
        let i = (y * width + x) * 4
        return Color(alpha: pixels[i + 3], red: pixels[i], green: pixels[i + 1], blue: pixels[i + 2])
    }

    /// Used by backends. Writes RGBA bytes at pixel index `index` (already multiplied by 4).
    public mutating func write(index: Int, red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) {
        pixels[index] = red
        pixels[index + 1] = green
        pixels[index + 2] = blue
        pixels[index + 3] = alpha
    }
}

/// A rendering backend turns a `Picture` into pixels. Backends are interchangeable (Skia, Metal, software…).
public protocol RenderBackend: Sendable {
    var name: String { get }
    func render(_ picture: Picture, into framebuffer: inout Framebuffer)
    /// Measures text for this backend. Backends with a font engine return it; others use `ApproximateTextLayout`.
    var textLayout: any TextLayoutEngine { get }
}

extension RenderBackend {
    public var textLayout: any TextLayoutEngine { ApproximateTextLayout() }
}

extension RenderBackend {
    public func render(_ layer: Layer, into framebuffer: inout Framebuffer) {
        render(layer.flatten(), into: &framebuffer)
    }
}
