/// A value that can be blended between two states, for animation (Flutter's `lerp` methods).
///
/// `t` is usually in 0...1. Curves such as `Curve.elasticOut` can go outside it, so conformers should not clamp.
public protocol Lerpable {
    /// The value `t` of the way from `a` to `b`: `a` at 0 and `b` at 1.
    static func lerp(_ a: Self, _ b: Self, _ t: Double) -> Self
}

extension Double: Lerpable {
    public static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
}

extension Offset: Lerpable {
    public static func lerp(_ a: Offset, _ b: Offset, _ t: Double) -> Offset {
        Offset(dx: .lerp(a.dx, b.dx, t), dy: .lerp(a.dy, b.dy, t))
    }
}

extension Size: Lerpable {
    public static func lerp(_ a: Size, _ b: Size, _ t: Double) -> Size {
        Size(width: .lerp(a.width, b.width, t), height: .lerp(a.height, b.height, t))
    }
}

extension EdgeInsets: Lerpable {
    public static func lerp(_ a: EdgeInsets, _ b: EdgeInsets, _ t: Double) -> EdgeInsets {
        EdgeInsets(
            top: .lerp(a.top, b.top, t), left: .lerp(a.left, b.left, t), bottom: .lerp(a.bottom, b.bottom, t),
            right: .lerp(a.right, b.right, t))
    }
}

extension Rect: Lerpable {
    public static func lerp(_ a: Rect, _ b: Rect, _ t: Double) -> Rect {
        Rect(
            left: .lerp(a.left, b.left, t), top: .lerp(a.top, b.top, t), right: .lerp(a.right, b.right, t),
            bottom: .lerp(a.bottom, b.bottom, t))
    }
}

extension Color: Lerpable {
    /// Blends each of alpha, red, green and blue linearly, rounding to the nearest step and clamping to 0...255.
    public static func lerp(_ a: Color, _ b: Color, _ t: Double) -> Color {
        func channel(_ x: UInt8, _ y: UInt8) -> UInt8 {
            UInt8(Swift.min(Swift.max(Double.lerp(Double(x), Double(y), t).rounded(), 0), 255))
        }
        return Color(
            alpha: channel(a.alpha, b.alpha), red: channel(a.red, b.red), green: channel(a.green, b.green),
            blue: channel(a.blue, b.blue))
    }
}

/// A function from the progress of an animation (0...1) to the progress that is applied (Flutter's Curve).
/// It maps 0 to 0 and 1 to 1.
public struct Curve: Sendable {
    private let function: @Sendable (Double) -> Double

    /// Creates a curve from `function`.
    public init(_ function: @escaping @Sendable (Double) -> Double) {
        self.function = function
    }

    /// The applied progress at `t`. Values outside 0...1 are clamped first.
    public func transform(_ t: Double) -> Double {
        let clamped = Swift.min(Swift.max(t, 0), 1)
        if clamped == 0 || clamped == 1 { return clamped }
        return function(clamped)
    }

    /// No easing.
    public static let linear = Curve { $0 }
    /// Starts slowly, then speeds up (cubic bezier 0.42, 0, 1, 1).
    public static let easeIn = cubic(0.42, 0, 1, 1)
    /// Starts fast, then slows down (0, 0, 0.58, 1).
    public static let easeOut = cubic(0, 0, 0.58, 1)
    /// Slow at both ends (0.42, 0, 0.58, 1).
    public static let easeInOut = cubic(0.42, 0, 0.58, 1)
    /// The standard Material curve (0.4, 0, 0.2, 1).
    public static let fastOutSlowIn = cubic(0.4, 0, 0.2, 1)
    /// Falls to the end with a few bounces.
    public static let bounceOut = Curve { t in
        let n1 = 7.5625
        let d1 = 2.75
        if t < 1 / d1 { return n1 * t * t }
        if t < 2 / d1 {
            let u = t - 1.5 / d1
            return n1 * u * u + 0.75
        }
        if t < 2.5 / d1 {
            let u = t - 2.25 / d1
            return n1 * u * u + 0.9375
        }
        let u = t - 2.625 / d1
        return n1 * u * u + 0.984375
    }

    /// A cubic bezier through (0, 0) and (1, 1) with control points (`a`, `b`) and (`c`, `d`), like CSS
    /// `cubic-bezier`. `a` and `c` must be in 0...1.
    public static func cubic(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Curve {
        Curve { x in
            func sample(_ u: Double, _ p1: Double, _ p2: Double) -> Double {
                3 * p1 * u * (1 - u) * (1 - u) + 3 * p2 * u * u * (1 - u) + u * u * u
            }
            // Bisect for the curve parameter whose x is the input, then read y there.
            var low = 0.0
            var high = 1.0
            var u = x
            for _ in 0..<40 {
                let current = sample(u, a, c)
                if Swift.abs(current - x) < 1e-6 { break }
                if current < x { low = u } else { high = u }
                u = (low + high) / 2
            }
            return sample(u, b, d)
        }
    }

    /// This curve run backwards: it ends where this one starts.
    public var flipped: Curve {
        let base = self
        return Curve { 1 - base.transform(1 - $0) }
    }

    /// This curve confined to the part of the animation from `begin` to `end` (both in 0...1). Before `begin` it is 0,
    /// after `end` it is 1.
    public func interval(_ begin: Double, _ end: Double) -> Curve {
        let base = self
        return Curve { t in
            guard end > begin else { return t >= end ? 1 : 0 }
            return base.transform((t - begin) / (end - begin))
        }
    }
}

/// The values between `begin` and `end`, as a function of progress (Flutter's Tween).
public struct Tween<Value: Lerpable> {
    /// The value at progress 0.
    public var begin: Value
    /// The value at progress 1.
    public var end: Value

    /// Creates a tween.
    public init(begin: Value, end: Value) {
        self.begin = begin
        self.end = end
    }

    /// The value at progress `t`.
    public func transform(_ t: Double) -> Value {
        Value.lerp(begin, end, t)
    }
}
