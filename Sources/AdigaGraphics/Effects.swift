import AdigaFoundation

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(CRT)
import CRT
#endif

public enum TileMode: Hashable, Sendable {
    case clamp
    case repeated
    case mirror
}

/// Gradient shaders. A shader replaces the paint's solid color per pixel.
/// Gradients interpolate straight RGBA linearly in sRGB space (no linearization in M0).
public enum Shader: Hashable, Sendable {
    case linearGradient(from: Offset, to: Offset, colors: [Color], stops: [Double], tileMode: TileMode)
    case radialGradient(center: Offset, radius: Double, colors: [Color], stops: [Double], tileMode: TileMode)
    /// Angles in radians; the gradient runs from `startAngle` to `endAngle` clockwise and clamps outside.
    case sweepGradient(center: Offset, startAngle: Double, endAngle: Double, colors: [Color], stops: [Double])

    /// Color at device-space point `p`.
    public func color(at p: Offset) -> Color {
        switch self {
        case let .linearGradient(from, to, colors, stops, tile):
            let d = to - from
            let len2 = d.dx * d.dx + d.dy * d.dy
            let rel = p - from
            let t = len2 == 0 ? 0 : (rel.dx * d.dx + rel.dy * d.dy) / len2
            return Shader.sample(t, colors, stops, tile)
        case let .radialGradient(center, radius, colors, stops, tile):
            let t = radius <= 0 ? 0 : (p - center).distance / radius
            return Shader.sample(t, colors, stops, tile)
        case let .sweepGradient(center, start, end, colors, stops):
            let twoPi = 2 * Double.pi
            var angle = atan2(p.dy - center.dy, p.dx - center.dx) - start
            angle = angle.truncatingRemainder(dividingBy: twoPi)
            if angle < 0 { angle += twoPi }
            let span = end - start
            let t = span == 0 ? 0 : angle / span
            return Shader.sample(t, colors, stops, .clamp)
        }
    }

    static func sample(_ raw: Double, _ colors: [Color], _ stops: [Double], _ tile: TileMode) -> Color {
        precondition(!colors.isEmpty && colors.count == stops.count, "gradient needs one stop per color")
        var t: Double
        switch tile {
        case .clamp:
            t = Swift.min(Swift.max(raw, 0), 1)
        case .repeated:
            t = raw - raw.rounded(.down)
        case .mirror:
            var m = raw.truncatingRemainder(dividingBy: 2)
            if m < 0 { m += 2 }
            t = m > 1 ? 2 - m : m
        }
        if colors.count == 1 || t <= stops[0] { return colors[0] }
        if t >= stops[stops.count - 1] { return colors[colors.count - 1] }
        for i in 0..<(stops.count - 1) where t <= stops[i + 1] {
            let span = stops[i + 1] - stops[i]
            let f = span <= 0 ? 1 : (t - stops[i]) / span
            return lerp(colors[i], colors[i + 1], f)
        }
        return colors[colors.count - 1]
    }

    static func lerp(_ a: Color, _ b: Color, _ f: Double) -> Color {
        func mix(_ x: UInt8, _ y: UInt8) -> UInt8 {
            UInt8(Swift.min(255, Swift.max(0, (Double(x) + (Double(y) - Double(x)) * f).rounded())))
        }
        return Color(alpha: mix(a.alpha, b.alpha), red: mix(a.red, b.red),
                     green: mix(a.green, b.green), blue: mix(a.blue, b.blue))
    }
}

/// Per-pixel color transforms applied to a layer.
public enum ColorFilter: Hashable, Sendable {
    /// Multiplies each channel (including alpha) by the matching channel of the color.
    case modulate(Color)
    /// Rec. 709 luminance in RGB, alpha unchanged.
    case grayscale
    /// A 4x5 matrix in row-major order (Skia's `SkColorMatrix` layout): 20 values. Each output channel is
    /// `row · (r, g, b, a) + offset`, with channels and offsets in 0...1. The result is clamped.
    case matrix([Double])

    /// The matrix for `amount` of saturation: 1 is unchanged, 0 is grayscale, above 1 over-saturates.
    public static func saturation(_ amount: Double) -> ColorFilter {
        let s = amount
        let r = 0.2126 * (1 - s), g = 0.7152 * (1 - s), b = 0.0722 * (1 - s)
        return .matrix([
            r + s, g, b, 0, 0,
            r, g + s, b, 0, 0,
            r, g, b + s, 0, 0,
            0, 0, 0, 1, 0,
        ])
    }

    /// Adds `amount` to each colour channel: 0 is unchanged, 1 is white, -1 is black.
    public static func brightness(_ amount: Double) -> ColorFilter {
        .matrix([
            1, 0, 0, 0, amount,
            0, 1, 0, 0, amount,
            0, 0, 1, 0, amount,
            0, 0, 0, 1, 0,
        ])
    }

    /// Scales each colour channel about mid-grey: 1 is unchanged, 0 is flat grey, above 1 adds contrast.
    public static func contrast(_ amount: Double) -> ColorFilter {
        let offset = 0.5 * (1 - amount)
        return .matrix([
            amount, 0, 0, 0, offset,
            0, amount, 0, 0, offset,
            0, 0, amount, 0, offset,
            0, 0, 0, 1, 0,
        ])
    }

    /// Turns the hue by `radians` about the grey axis.
    public static func hueRotation(_ radians: Double) -> ColorFilter {
        let c = cos(radians), s = sin(radians)
        return .matrix([
            0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0,
            0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
            0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0,
            0, 0, 0, 1, 0,
        ])
    }

    public func apply(to c: Color) -> Color {
        switch self {
        case .modulate(let m):
            return Color(
                alpha: UInt8(Int(c.alpha) * Int(m.alpha) / 255),
                red: UInt8(Int(c.red) * Int(m.red) / 255),
                green: UInt8(Int(c.green) * Int(m.green) / 255),
                blue: UInt8(Int(c.blue) * Int(m.blue) / 255))
        case .grayscale:
            let luma = (0.2126 * Double(c.red) + 0.7152 * Double(c.green) + 0.0722 * Double(c.blue)).rounded()
            let v = UInt8(Swift.min(255, Swift.max(0, luma)))
            return Color(alpha: c.alpha, red: v, green: v, blue: v)
        case .matrix(let m):
            guard m.count == 20 else { return c }
            let input = [Double(c.red) / 255, Double(c.green) / 255, Double(c.blue) / 255, Double(c.alpha) / 255]
            func channel(_ row: Int) -> UInt8 {
                let base = row * 5
                let v = m[base] * input[0] + m[base + 1] * input[1] + m[base + 2] * input[2]
                    + m[base + 3] * input[3] + m[base + 4]
                return UInt8((Swift.min(1, Swift.max(0, v)) * 255).rounded())
            }
            return Color(alpha: channel(3), red: channel(0), green: channel(1), blue: channel(2))
        }
    }
}

/// Descriptor for a blur-type image filter. Recorded in the display list; backends that do not implement it ignore it (M0 software backend does).
public enum ImageFilter: Hashable, Sendable {
    case blur(sigmaX: Double, sigmaY: Double)
}

/// Drop-shadow parameters (Flutter's `Shadow`).
public struct Shadow: Hashable, Sendable {
    public var color: Color
    public var offset: Offset
    public var blurRadius: Double

    public init(color: Color, offset: Offset, blurRadius: Double) {
        self.color = color
        self.offset = offset
        self.blurRadius = blurRadius
    }
}

/// A shadow cast by a rounded rectangle, grown by `spreadRadius` (Flutter's `BoxShadow`).
public struct BoxShadow: Hashable, Sendable {
    public var shadow: Shadow
    public var spreadRadius: Double
    public var shape: RRect

    public init(shadow: Shadow, spreadRadius: Double, shape: RRect) {
        self.shadow = shadow
        self.spreadRadius = spreadRadius
        self.shape = shape
    }
}

/// Effects applied to a whole layer when it is composited back.
public struct LayerEffects: Hashable, Sendable {
    public var opacity: Double
    public var colorFilter: ColorFilter?
    public var imageFilter: ImageFilter?
    /// Blur applied to the backdrop under the layer. Recorded; backends without backdrop support ignore it.
    public var backdropFilter: ImageFilter?

    public init(
        opacity: Double = 1,
        colorFilter: ColorFilter? = nil,
        imageFilter: ImageFilter? = nil,
        backdropFilter: ImageFilter? = nil
    ) {
        self.opacity = opacity
        self.colorFilter = colorFilter
        self.imageFilter = imageFilter
        self.backdropFilter = backdropFilter
    }
}
