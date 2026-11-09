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

public enum PathVerb: Hashable, Sendable {
    case move(Offset)
    case line(Offset)
    case quadratic(control: Offset, to: Offset)
    case cubic(control1: Offset, control2: Offset, to: Offset)
    case close
}

public enum FillRule: Hashable, Sendable {
    case nonZero
    case evenOdd
}

/// An open or closed polyline produced by flattening a `Path`.
public struct Polyline: Hashable, Sendable {
    public var points: [Offset]
    public var isClosed: Bool

    public init(points: [Offset], isClosed: Bool) {
        self.points = points
        self.isClosed = isClosed
    }
}

/// A vector outline made of move, line, quadratic and cubic segments.
public struct Path: Hashable, Sendable {
    /// Number of line segments each curve is flattened into. Fixed for M0; adaptive flattening is a later task.
    public static let segmentsPerCurve = 16

    public private(set) var verbs: [PathVerb] = []
    public var fillRule: FillRule = .nonZero
    private var subpathStart: Offset?
    private var current: Offset?

    public init() {}

    public mutating func moveTo(_ p: Offset) {
        verbs.append(.move(p))
        subpathStart = p
        current = p
    }

    public mutating func lineTo(_ p: Offset) {
        if current == nil { moveTo(p); return }
        verbs.append(.line(p))
        current = p
    }

    public mutating func quadraticTo(control: Offset, to p: Offset) {
        if current == nil { moveTo(control) }
        verbs.append(.quadratic(control: control, to: p))
        current = p
    }

    public mutating func cubicTo(control1: Offset, control2: Offset, to p: Offset) {
        if current == nil { moveTo(control1) }
        verbs.append(.cubic(control1: control1, control2: control2, to: p))
        current = p
    }

    public mutating func close() {
        guard current != nil else { return }
        verbs.append(.close)
        current = subpathStart
    }

    public mutating func addRect(_ rect: Rect) {
        moveTo(rect.topLeft)
        lineTo(rect.topRight)
        lineTo(rect.bottomRight)
        lineTo(rect.bottomLeft)
        close()
    }

    public mutating func addOval(_ rect: Rect) {
        addRRect(RRect(
            rect: rect,
            topLeft: Radius(x: rect.width / 2, y: rect.height / 2),
            topRight: Radius(x: rect.width / 2, y: rect.height / 2),
            bottomRight: Radius(x: rect.width / 2, y: rect.height / 2),
            bottomLeft: Radius(x: rect.width / 2, y: rect.height / 2)
        ))
    }

    /// Rounded rectangle built from cubic corner arcs (kappa = 0.5523 approximates a quarter ellipse).
    public mutating func addRRect(_ rrect: RRect) {
        let r = rrect.scaledToFit
        let rect = r.rect
        let k = 0.5522847498
        moveTo(Offset(dx: rect.left + r.topLeft.x, dy: rect.top))
        lineTo(Offset(dx: rect.right - r.topRight.x, dy: rect.top))
        cubicTo(
            control1: Offset(dx: rect.right - r.topRight.x + k * r.topRight.x, dy: rect.top),
            control2: Offset(dx: rect.right, dy: rect.top + r.topRight.y - k * r.topRight.y),
            to: Offset(dx: rect.right, dy: rect.top + r.topRight.y))
        lineTo(Offset(dx: rect.right, dy: rect.bottom - r.bottomRight.y))
        cubicTo(
            control1: Offset(dx: rect.right, dy: rect.bottom - r.bottomRight.y + k * r.bottomRight.y),
            control2: Offset(dx: rect.right - r.bottomRight.x + k * r.bottomRight.x, dy: rect.bottom),
            to: Offset(dx: rect.right - r.bottomRight.x, dy: rect.bottom))
        lineTo(Offset(dx: rect.left + r.bottomLeft.x, dy: rect.bottom))
        cubicTo(
            control1: Offset(dx: rect.left + r.bottomLeft.x - k * r.bottomLeft.x, dy: rect.bottom),
            control2: Offset(dx: rect.left, dy: rect.bottom - r.bottomLeft.y + k * r.bottomLeft.y),
            to: Offset(dx: rect.left, dy: rect.bottom - r.bottomLeft.y))
        lineTo(Offset(dx: rect.left, dy: rect.top + r.topLeft.y))
        cubicTo(
            control1: Offset(dx: rect.left, dy: rect.top + r.topLeft.y - k * r.topLeft.y),
            control2: Offset(dx: rect.left + r.topLeft.x - k * r.topLeft.x, dy: rect.top),
            to: Offset(dx: rect.left + r.topLeft.x, dy: rect.top))
        close()
    }

    /// Elliptical arc inscribed in `rect`, from `startAngle` sweeping `sweepAngle` radians
    /// (0 is the rightmost point; positive sweeps clockwise on screen). Built from cubic segments of at most 90 degrees.
    public mutating func addArc(_ rect: Rect, startAngle: Double, sweepAngle: Double) {
        guard sweepAngle != 0 else { return }
        let cx = rect.center.dx, cy = rect.center.dy
        let rx = rect.width / 2, ry = rect.height / 2
        func point(_ t: Double) -> Offset { Offset(dx: cx + rx * cos(t), dy: cy + ry * sin(t)) }
        func tangent(_ t: Double) -> Offset { Offset(dx: -rx * sin(t), dy: ry * cos(t)) }

        let segments = Swift.max(1, Int((Swift.abs(sweepAngle) / (Double.pi / 2)).rounded(.up)))
        let step = sweepAngle / Double(segments)
        let k = 4.0 / 3.0 * tan(step / 4)
        var t0 = startAngle
        let start = point(t0)
        if current == nil { moveTo(start) } else { lineTo(start) }
        for _ in 0..<segments {
            let t1 = t0 + step
            let p0 = point(t0), p1 = point(t1)
            let d0 = tangent(t0), d1 = tangent(t1)
            cubicTo(
                control1: Offset(dx: p0.dx + d0.dx * k, dy: p0.dy + d0.dy * k),
                control2: Offset(dx: p1.dx - d1.dx * k, dy: p1.dy - d1.dy * k),
                to: p1)
            t0 = t1
        }
    }

    /// Flattens curves into polylines. Each `move` starts a new polyline.
    public func flattened() -> [Polyline] {
        var result: [Polyline] = []
        var current: Polyline?
        var start: Offset = .zero

        func ensureCurrent() {
            if current == nil { current = Polyline(points: [start], isClosed: false) }
        }
        func flush() {
            if let c = current, !c.points.isEmpty { result.append(c) }
            current = nil
        }

        for verb in verbs {
            switch verb {
            case .move(let p):
                flush()
                current = Polyline(points: [p], isClosed: false)
                start = p
            case .line(let p):
                ensureCurrent()
                current!.points.append(p)
            case .quadratic(let c, let end):
                ensureCurrent()
                let p0 = current!.points.last ?? start
                for i in 1...Path.segmentsPerCurve {
                    let t = Double(i) / Double(Path.segmentsPerCurve)
                    let mt = 1 - t
                    let x = mt * mt * p0.dx + 2 * mt * t * c.dx + t * t * end.dx
                    let y = mt * mt * p0.dy + 2 * mt * t * c.dy + t * t * end.dy
                    current!.points.append(Offset(dx: x, dy: y))
                }
            case .cubic(let c1, let c2, let end):
                ensureCurrent()
                let p0 = current!.points.last ?? start
                for i in 1...Path.segmentsPerCurve {
                    let t = Double(i) / Double(Path.segmentsPerCurve)
                    let mt = 1 - t
                    let a = mt * mt * mt
                    let b = 3 * mt * mt * t
                    let c = 3 * mt * t * t
                    let d = t * t * t
                    let x = a * p0.dx + b * c1.dx + c * c2.dx + d * end.dx
                    let y = a * p0.dy + b * c1.dy + c * c2.dy + d * end.dy
                    current!.points.append(Offset(dx: x, dy: y))
                }
            case .close:
                if current != nil {
                    current!.isClosed = true
                    flush()
                }
            }
        }
        flush()
        return result
    }

    /// Tight bounds of the flattened outline (curves included).
    public var bounds: Rect? {
        PolygonGeometry.bounds(flattened().map { $0.points })
    }

    /// Hit test honoring `fillRule`. Points exactly on an edge are not guaranteed to be inside.
    public func contains(_ point: Offset) -> Bool {
        PolygonGeometry.contains(flattened().map { $0.points }, point: point, evenOdd: fillRule == .evenOdd)
    }

    /// Bounding box of all points, including control points (a conservative bound for curves).
    public var controlBounds: Rect? {
        var points: [Offset] = []
        for verb in verbs {
            switch verb {
            case .move(let p), .line(let p): points.append(p)
            case .quadratic(let c, let p): points += [c, p]
            case .cubic(let c1, let c2, let p): points += [c1, c2, p]
            case .close: break
            }
        }
        guard let first = points.first else { return nil }
        var box = Rect(left: first.dx, top: first.dy, right: first.dx, bottom: first.dy)
        for p in points.dropFirst() {
            box = Rect(
                left: Swift.min(box.left, p.dx), top: Swift.min(box.top, p.dy),
                right: Swift.max(box.right, p.dx), bottom: Swift.max(box.bottom, p.dy))
        }
        return box
    }
}
