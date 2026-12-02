import AdigaFoundation
import AdigaGraphics

/// The radius of each corner of a box, in logical points (Flutter's BorderRadius, with one radius per corner).
public struct CornerRadii: Hashable, Sendable {
    /// Radius of the top-left corner.
    public var topLeft: Double
    /// Radius of the top-right corner.
    public var topRight: Double
    /// Radius of the bottom-right corner.
    public var bottomRight: Double
    /// Radius of the bottom-left corner.
    public var bottomLeft: Double

    /// No rounding.
    public static let zero = CornerRadii()

    /// Creates corner radii. Each corner defaults to square.
    public init(topLeft: Double = 0, topRight: Double = 0, bottomRight: Double = 0, bottomLeft: Double = 0) {
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomRight = bottomRight
        self.bottomLeft = bottomLeft
    }

    /// The same radius on every corner.
    public static func all(_ radius: Double) -> CornerRadii {
        CornerRadii(topLeft: radius, topRight: radius, bottomRight: radius, bottomLeft: radius)
    }

    /// True when any corner is rounded.
    public var isRounded: Bool {
        topLeft > 0 || topRight > 0 || bottomRight > 0 || bottomLeft > 0
    }

    /// The same radii with `inset` taken off each corner, never below zero.
    public func reduced(by inset: Double) -> CornerRadii {
        CornerRadii(
            topLeft: Swift.max(0, topLeft - inset), topRight: Swift.max(0, topRight - inset),
            bottomRight: Swift.max(0, bottomRight - inset), bottomLeft: Swift.max(0, bottomLeft - inset))
    }
}

/// One edge of a border: its width and color. A width of zero draws nothing (Flutter's BorderSide).
public struct BorderSide: Hashable, Sendable {
    /// Width in logical points.
    public var width: Double
    /// Color of the edge.
    public var color: Color

    /// No edge.
    public static let none = BorderSide(width: 0)

    /// Creates an edge. The default is a black 1-point line.
    public init(width: Double = 1, color: Color = .black) {
        self.width = width
        self.color = color
    }
}

/// The four edges of a border, each with its own width and color (Flutter's Border). Corners are drawn square.
public struct BorderSides: Hashable, Sendable {
    /// The top edge.
    public var top: BorderSide
    /// The right edge.
    public var right: BorderSide
    /// The bottom edge.
    public var bottom: BorderSide
    /// The left edge.
    public var left: BorderSide

    /// Creates a border. Each edge defaults to none.
    public init(top: BorderSide = .none, right: BorderSide = .none, bottom: BorderSide = .none, left: BorderSide = .none) {
        self.top = top
        self.right = right
        self.bottom = bottom
        self.left = left
    }

    /// The same edge on all four sides.
    public static func all(_ side: BorderSide) -> BorderSides {
        BorderSides(top: side, right: side, bottom: side, left: side)
    }

    /// True when all four edges are the same.
    public var isUniform: Bool {
        right == top && bottom == top && left == top
    }
}

/// A straight gradient between two points of a box, given as alignments (Flutter's LinearGradient). `begin` and `end`
/// are alignments in the box: `topLeft` is the start of the first color and `bottomRight` the end of the last.
/// The colors are interpolated in sRGB, and the gradient clamps outside its span.
public struct LinearGradient: Hashable, Sendable {
    /// Where the first color is, as an alignment in the box.
    public var begin: Alignment
    /// Where the last color is, as an alignment in the box.
    public var end: Alignment
    /// At least two colors.
    public var colors: [Color]
    /// One position per color, from 0 to 1. Nil spaces the colors evenly.
    public var stops: [Double]?

    /// Creates a gradient. Give at least two colors, and one stop per color when `stops` is set.
    public init(
        begin: Alignment = .centerLeft,
        end: Alignment = .centerRight,
        colors: [Color],
        stops: [Double]? = nil
    ) {
        precondition(colors.count >= 2, "a LinearGradient needs at least two colors")
        precondition(stops == nil || stops?.count == colors.count, "a LinearGradient needs one stop per color")
        self.begin = begin
        self.end = end
        self.colors = colors
        self.stops = stops
    }

    /// The painter's shader for a box at `rect`.
    public func shader(in rect: Rect) -> Shader {
        let from = Offset(dx: rect.left + (begin.x + 1) / 2 * rect.width, dy: rect.top + (begin.y + 1) / 2 * rect.height)
        let to = Offset(dx: rect.left + (end.x + 1) / 2 * rect.width, dy: rect.top + (end.y + 1) / 2 * rect.height)
        return .linearGradient(from: from, to: to, colors: colors, stops: resolvedStops(stops, count: colors.count), tileMode: .clamp)
    }
}

/// A circular gradient from a centre point outwards (Flutter's RadialGradient). The centre is an alignment in the box,
/// and `radius` is a fraction of the box's shorter side (0.5 reaches the nearest edge's midpoint). The colors clamp past
/// the radius.
public struct RadialGradient: Hashable, Sendable {
    /// The centre, as an alignment in the box.
    public var center: Alignment
    /// The radius as a fraction of the shorter side of the box. Must be positive.
    public var radius: Double
    /// At least two colors.
    public var colors: [Color]
    /// One position per color, from 0 (the centre) to 1 (the radius). Nil spaces the colors evenly.
    public var stops: [Double]?

    /// Creates a radial gradient. Give at least two colors, and one stop per color when `stops` is set.
    public init(center: Alignment = .center, radius: Double = 0.5, colors: [Color], stops: [Double]? = nil) {
        precondition(colors.count >= 2, "a RadialGradient needs at least two colors")
        precondition(radius > 0, "a RadialGradient needs a positive radius")
        precondition(stops == nil || stops?.count == colors.count, "a RadialGradient needs one stop per color")
        self.center = center
        self.radius = radius
        self.colors = colors
        self.stops = stops
    }

    /// The painter's shader for a box at `rect`.
    public func shader(in rect: Rect) -> Shader {
        let centre = Offset(
            dx: rect.left + (center.x + 1) / 2 * rect.width, dy: rect.top + (center.y + 1) / 2 * rect.height)
        return .radialGradient(
            center: centre, radius: radius * Swift.min(rect.width, rect.height), colors: colors,
            stops: resolvedStops(stops, count: colors.count), tileMode: .clamp)
    }
}

/// A gradient that sweeps around a centre point (Flutter's SweepGradient). Angles are in radians, measured clockwise from
/// the positive x axis. The colors clamp outside the sweep.
public struct SweepGradient: Hashable, Sendable {
    /// The centre, as an alignment in the box.
    public var center: Alignment
    /// The angle where the first color starts, in radians.
    public var startAngle: Double
    /// The angle where the last color ends, in radians. Must be greater than `startAngle`.
    public var endAngle: Double
    /// At least two colors.
    public var colors: [Color]
    /// One position per color, from 0 (`startAngle`) to 1 (`endAngle`). Nil spaces the colors evenly.
    public var stops: [Double]?

    /// Creates a sweep gradient. A full turn is the default.
    public init(
        center: Alignment = .center,
        startAngle: Double = 0,
        endAngle: Double = 2 * Double.pi,
        colors: [Color],
        stops: [Double]? = nil
    ) {
        precondition(colors.count >= 2, "a SweepGradient needs at least two colors")
        precondition(endAngle > startAngle, "a SweepGradient needs endAngle greater than startAngle")
        precondition(stops == nil || stops?.count == colors.count, "a SweepGradient needs one stop per color")
        self.center = center
        self.startAngle = startAngle
        self.endAngle = endAngle
        self.colors = colors
        self.stops = stops
    }

    /// The painter's shader for a box at `rect`.
    public func shader(in rect: Rect) -> Shader {
        let centre = Offset(
            dx: rect.left + (center.x + 1) / 2 * rect.width, dy: rect.top + (center.y + 1) / 2 * rect.height)
        return .sweepGradient(
            center: centre, startAngle: startAngle, endAngle: endAngle, colors: colors,
            stops: resolvedStops(stops, count: colors.count))
    }
}

/// The stop positions of a gradient: `stops` when given, otherwise `count` positions spaced evenly from 0 to 1.
func resolvedStops(_ stops: [Double]?, count: Int) -> [Double] {
    stops ?? (0..<count).map { Double($0) / Double(count - 1) }
}
