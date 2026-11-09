/// A 2D position or displacement in logical pixels.
public struct Offset: Hashable, Sendable {
    public var dx: Double
    public var dy: Double

    public static let zero = Offset(dx: 0, dy: 0)

    public init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }

    public var distance: Double { (dx * dx + dy * dy).squareRoot() }

    public static func + (lhs: Offset, rhs: Offset) -> Offset {
        Offset(dx: lhs.dx + rhs.dx, dy: lhs.dy + rhs.dy)
    }

    public static func - (lhs: Offset, rhs: Offset) -> Offset {
        Offset(dx: lhs.dx - rhs.dx, dy: lhs.dy - rhs.dy)
    }

    public static func * (lhs: Offset, rhs: Double) -> Offset {
        Offset(dx: lhs.dx * rhs, dy: lhs.dy * rhs)
    }

    public static prefix func - (value: Offset) -> Offset {
        Offset(dx: -value.dx, dy: -value.dy)
    }
}

/// A width/height pair in logical pixels.
public struct Size: Hashable, Sendable {
    public var width: Double
    public var height: Double

    public static let zero = Size(width: 0, height: 0)

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public var isEmpty: Bool { width <= 0 || height <= 0 }
}

/// An axis-aligned rectangle. `right` and `bottom` are exclusive edges.
public struct Rect: Hashable, Sendable {
    public var left: Double
    public var top: Double
    public var right: Double
    public var bottom: Double

    public static let zero = Rect(left: 0, top: 0, right: 0, bottom: 0)

    public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }

    public static func fromLTWH(_ left: Double, _ top: Double, _ width: Double, _ height: Double) -> Rect {
        Rect(left: left, top: top, right: left + width, bottom: top + height)
    }

    public static func fromOriginSize(_ origin: Offset, _ size: Size) -> Rect {
        fromLTWH(origin.dx, origin.dy, size.width, size.height)
    }

    public var width: Double { right - left }
    public var height: Double { bottom - top }
    public var size: Size { Size(width: width, height: height) }
    public var topLeft: Offset { Offset(dx: left, dy: top) }
    public var topRight: Offset { Offset(dx: right, dy: top) }
    public var bottomRight: Offset { Offset(dx: right, dy: bottom) }
    public var bottomLeft: Offset { Offset(dx: left, dy: bottom) }
    public var center: Offset { Offset(dx: (left + right) / 2, dy: (top + bottom) / 2) }
    public var isEmpty: Bool { right <= left || bottom <= top }

    /// Half-open containment: left/top edges are inside, right/bottom edges are outside.
    public func contains(_ point: Offset) -> Bool {
        point.dx >= left && point.dx < right && point.dy >= top && point.dy < bottom
    }

    /// May return an empty rect (right < left or bottom < top) when the inputs do not overlap.
    public func intersect(_ other: Rect) -> Rect {
        Rect(
            left: Swift.max(left, other.left),
            top: Swift.max(top, other.top),
            right: Swift.min(right, other.right),
            bottom: Swift.min(bottom, other.bottom)
        )
    }

    public func union(_ other: Rect) -> Rect {
        if isEmpty { return other }
        if other.isEmpty { return self }
        return Rect(
            left: Swift.min(left, other.left),
            top: Swift.min(top, other.top),
            right: Swift.max(right, other.right),
            bottom: Swift.max(bottom, other.bottom)
        )
    }

    public func translated(by offset: Offset) -> Rect {
        Rect(left: left + offset.dx, top: top + offset.dy, right: right + offset.dx, bottom: bottom + offset.dy)
    }

    public func inflated(by delta: Double) -> Rect {
        Rect(left: left - delta, top: top - delta, right: right + delta, bottom: bottom + delta)
    }
}

/// Elliptical corner radius (x = horizontal radius, y = vertical radius).
public struct Radius: Hashable, Sendable {
    public var x: Double
    public var y: Double

    public static let zero = Radius(x: 0, y: 0)

    public static func circular(_ radius: Double) -> Radius {
        Radius(x: radius, y: radius)
    }

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func scaled(by factor: Double) -> Radius {
        Radius(x: x * factor, y: y * factor)
    }
}

/// A rectangle with independent elliptical corner radii.
public struct RRect: Hashable, Sendable {
    public var rect: Rect
    public var topLeft: Radius
    public var topRight: Radius
    public var bottomRight: Radius
    public var bottomLeft: Radius

    public init(rect: Rect, topLeft: Radius, topRight: Radius, bottomRight: Radius, bottomLeft: Radius) {
        self.rect = rect
        self.topLeft = topLeft
        self.topRight = topRight
        self.bottomRight = bottomRight
        self.bottomLeft = bottomLeft
    }

    public init(rect: Rect, radius: Double) {
        self.init(
            rect: rect,
            topLeft: .circular(radius), topRight: .circular(radius),
            bottomRight: .circular(radius), bottomLeft: .circular(radius)
        )
    }

    /// Radii scaled down uniformly so that adjacent corners never overlap (matches Flutter's rule).
    public var scaledToFit: RRect {
        var factor = 1.0
        func limit(_ length: Double, _ sum: Double) {
            if sum > length, sum > 0 { factor = Swift.min(factor, length / sum) }
        }
        limit(rect.width, topLeft.x + topRight.x)
        limit(rect.width, bottomLeft.x + bottomRight.x)
        limit(rect.height, topLeft.y + bottomLeft.y)
        limit(rect.height, topRight.y + bottomRight.y)
        guard factor < 1 else { return self }
        return RRect(
            rect: rect,
            topLeft: topLeft.scaled(by: factor), topRight: topRight.scaled(by: factor),
            bottomRight: bottomRight.scaled(by: factor), bottomLeft: bottomLeft.scaled(by: factor)
        )
    }

    public func translated(by offset: Offset) -> RRect {
        RRect(
            rect: rect.translated(by: offset),
            topLeft: topLeft, topRight: topRight, bottomRight: bottomRight, bottomLeft: bottomLeft
        )
    }

    public func contains(_ point: Offset) -> Bool {
        guard rect.contains(point) else { return false }
        let r = scaledToFit
        // Each corner: if the point is inside that corner's bounding box, test the corner ellipse.
        if point.dx < rect.left + r.topLeft.x, point.dy < rect.top + r.topLeft.y {
            return RRect.ellipseContains(
                center: Offset(dx: rect.left + r.topLeft.x, dy: rect.top + r.topLeft.y),
                radius: r.topLeft, point: point)
        }
        if point.dx > rect.right - r.topRight.x, point.dy < rect.top + r.topRight.y {
            return RRect.ellipseContains(
                center: Offset(dx: rect.right - r.topRight.x, dy: rect.top + r.topRight.y),
                radius: r.topRight, point: point)
        }
        if point.dx > rect.right - r.bottomRight.x, point.dy > rect.bottom - r.bottomRight.y {
            return RRect.ellipseContains(
                center: Offset(dx: rect.right - r.bottomRight.x, dy: rect.bottom - r.bottomRight.y),
                radius: r.bottomRight, point: point)
        }
        if point.dx < rect.left + r.bottomLeft.x, point.dy > rect.bottom - r.bottomLeft.y {
            return RRect.ellipseContains(
                center: Offset(dx: rect.left + r.bottomLeft.x, dy: rect.bottom - r.bottomLeft.y),
                radius: r.bottomLeft, point: point)
        }
        return true
    }

    private static func ellipseContains(center: Offset, radius: Radius, point: Offset) -> Bool {
        guard radius.x > 0, radius.y > 0 else { return true }
        let nx = (point.dx - center.dx) / radius.x
        let ny = (point.dy - center.dy) / radius.y
        return nx * nx + ny * ny <= 1
    }
}

/// Padding or margin on each edge.
public struct EdgeInsets: Hashable, Sendable {
    public var top: Double
    public var left: Double
    public var bottom: Double
    public var right: Double

    public static let zero = EdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

    public init(top: Double, left: Double, bottom: Double, right: Double) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    public static func all(_ value: Double) -> EdgeInsets {
        EdgeInsets(top: value, left: value, bottom: value, right: value)
    }

    public static func symmetric(horizontal: Double = 0, vertical: Double = 0) -> EdgeInsets {
        EdgeInsets(top: vertical, left: horizontal, bottom: vertical, right: horizontal)
    }

    public var horizontal: Double { left + right }
    public var vertical: Double { top + bottom }

    /// Shrinks `rect` by these insets.
    public func deflate(_ rect: Rect) -> Rect {
        Rect(
            left: rect.left + left,
            top: rect.top + top,
            right: rect.right - self.right,
            bottom: rect.bottom - bottom
        )
    }
}

/// Position of a child inside a parent, with x and y in -1...1 (-1 = start edge, 1 = end edge).
public struct Alignment: Hashable, Sendable {
    public var x: Double
    public var y: Double

    public static let topLeft = Alignment(x: -1, y: -1)
    public static let topCenter = Alignment(x: 0, y: -1)
    public static let topRight = Alignment(x: 1, y: -1)
    public static let centerLeft = Alignment(x: -1, y: 0)
    public static let center = Alignment(x: 0, y: 0)
    public static let centerRight = Alignment(x: 1, y: 0)
    public static let bottomLeft = Alignment(x: -1, y: 1)
    public static let bottomCenter = Alignment(x: 0, y: 1)
    public static let bottomRight = Alignment(x: 1, y: 1)

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// Returns the rect of `size` placed inside `rect` at this alignment.
    public func inscribe(_ size: Size, in rect: Rect) -> Rect {
        let left = rect.left + (rect.width - size.width) * (x + 1) / 2
        let top = rect.top + (rect.height - size.height) * (y + 1) / 2
        return Rect.fromLTWH(left, top, size.width, size.height)
    }
}
