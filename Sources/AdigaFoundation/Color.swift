/// An 8-bit-per-channel ARGB color, straight (non-premultiplied) alpha.
/// Layout: `0xAARRGGBB`.
public struct Color: Hashable, Sendable {
    public let value: UInt32

    public static let transparent = Color(value: 0x0000_0000)
    public static let black = Color(value: 0xFF00_0000)
    public static let white = Color(value: 0xFFFF_FFFF)

    public init(value: UInt32) {
        self.value = value
    }

    public init(alpha: UInt8, red: UInt8, green: UInt8, blue: UInt8) {
        value = UInt32(alpha) << 24 | UInt32(red) << 16 | UInt32(green) << 8 | UInt32(blue)
    }

    /// Parses `#RRGGBB` (opaque) or `#AARRGGBB`. The leading `#` is optional.
    public init?(hex: String) {
        var digits = Substring(hex)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard let v = UInt32(digits, radix: 16) else { return nil }
        switch digits.count {
        case 6: self.init(value: 0xFF00_0000 | v)
        case 8: self.init(value: v)
        default: return nil
        }
    }

    public var alpha: UInt8 { UInt8(truncatingIfNeeded: value >> 24) }
    public var red: UInt8 { UInt8(truncatingIfNeeded: value >> 16) }
    public var green: UInt8 { UInt8(truncatingIfNeeded: value >> 8) }
    public var blue: UInt8 { UInt8(truncatingIfNeeded: value) }

    /// Alpha as a fraction in 0...1.
    public var opacity: Double { Double(alpha) / 255 }

    /// Same color with alpha replaced by `opacity` (clamped to 0...1).
    public func withOpacity(_ opacity: Double) -> Color {
        let clamped = Swift.min(Swift.max(opacity, 0), 1)
        return Color(alpha: UInt8((clamped * 255).rounded()), red: red, green: green, blue: blue)
    }
}

/// A color with red, green and blue multiplied by alpha. Components are in 0...1.
public struct PremultipliedColor: Hashable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double
    public var alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }
}

extension Color {
    public var premultiplied: PremultipliedColor {
        let a = opacity
        return PremultipliedColor(
            red: Double(red) / 255 * a,
            green: Double(green) / 255 * a,
            blue: Double(blue) / 255 * a,
            alpha: a)
    }

    public init(premultiplied p: PremultipliedColor) {
        let a = p.alpha
        if a <= 0 {
            self = .transparent
        } else {
            func channel(_ v: Double) -> UInt8 {
                UInt8(Swift.min(255, Swift.max(0, (v / a * 255).rounded())))
            }
            self = Color(
                alpha: UInt8(Swift.min(255, Swift.max(0, (a * 255).rounded()))),
                red: channel(p.red), green: channel(p.green), blue: channel(p.blue))
        }
    }

    /// Porter-Duff source-over of straight-alpha colors. Computed in premultiplied space.
    public static func over(_ source: Color, _ destination: Color) -> Color {
        let s = source.premultiplied
        let d = destination.premultiplied
        let inverse = 1 - s.alpha
        return Color(premultiplied: PremultipliedColor(
            red: s.red + d.red * inverse,
            green: s.green + d.green * inverse,
            blue: s.blue + d.blue * inverse,
            alpha: s.alpha + d.alpha * inverse))
    }
}
