#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(CRT)
import CRT
#endif
import AdigaFoundation
import AdigaGraphics

/// Converts stroked polylines into a set of positively-oriented polygons whose union is the stroke.
/// Filled with nonzero winding, overlapping pieces never cancel, so the union is exact.
///
/// Approximations (M0): miter and bevel joins are drawn as round joins.
enum Stroker {
    static let circleSegments = 16

    static func polygons(for polylines: [Polyline], paint: Paint) -> [[Offset]] {
        let half = paint.strokeWidth / 2
        guard half > 0 else { return [] }
        var out: [[Offset]] = []

        for line in polylines {
            let pts = dedupe(line.points)
            if pts.isEmpty { continue }
            if pts.count == 1 {
                if paint.strokeCap == .round || paint.strokeCap == .square {
                    out.append(circle(center: pts[0], radius: half))
                }
                continue
            }

            let segmentCount = line.isClosed ? pts.count : pts.count - 1
            for i in 0..<segmentCount {
                let a = pts[i]
                let b = pts[(i + 1) % pts.count]
                out.append(segmentQuad(a, b, half: half))
            }

            // Joins at interior vertices (all vertices for closed lines).
            let joinIndices = line.isClosed ? Array(pts.indices) : Array(1..<(pts.count - 1))
            for i in joinIndices where paint.strokeJoin != .bevel {
                out.append(circle(center: pts[i], radius: half))
            }

            if !line.isClosed {
                switch paint.strokeCap {
                case .butt:
                    break
                case .round:
                    out.append(circle(center: pts[0], radius: half))
                    out.append(circle(center: pts[pts.count - 1], radius: half))
                case .square:
                    out.append(squareCap(at: pts[0], awayFrom: pts[1], half: half))
                    out.append(squareCap(at: pts[pts.count - 1], awayFrom: pts[pts.count - 2], half: half))
                }
            }
        }
        return out
    }

    private static func dedupe(_ points: [Offset]) -> [Offset] {
        var result: [Offset] = []
        for p in points {
            if let last = result.last, abs(last.dx - p.dx) < 1e-9, abs(last.dy - p.dy) < 1e-9 { continue }
            result.append(p)
        }
        // A closed loop whose last point repeats the first should not produce a zero-length closing segment.
        if result.count > 1, let first = result.first, let last = result.last,
           abs(first.dx - last.dx) < 1e-9, abs(first.dy - last.dy) < 1e-9 {
            result.removeLast()
        }
        return result
    }

    private static func segmentQuad(_ a: Offset, _ b: Offset, half: Double) -> [Offset] {
        let delta = b - a
        let length = delta.distance
        guard length > 0 else { return [] }
        let normal = Offset(dx: -delta.dy / length * half, dy: delta.dx / length * half)
        return orientedPositive([a + normal, b + normal, b - normal, a - normal])
    }

    private static func squareCap(at p: Offset, awayFrom other: Offset, half: Double) -> [Offset] {
        let delta = p - other
        let length = delta.distance
        guard length > 0 else { return [] }
        let dir = Offset(dx: delta.dx / length * half, dy: delta.dy / length * half)
        let normal = Offset(dx: -dir.dy, dy: dir.dx)
        return orientedPositive([
            p + normal, p + normal + dir,
            p - normal + dir, p - normal,
        ])
    }

    private static func circle(center: Offset, radius: Double) -> [Offset] {
        var points: [Offset] = []
        points.reserveCapacity(circleSegments)
        for i in 0..<circleSegments {
            let angle = 2 * Double.pi * Double(i) / Double(circleSegments)
            points.append(Offset(dx: center.dx + radius * cos(angle), dy: center.dy + radius * sin(angle)))
        }
        return orientedPositive(points)
    }

    private static func orientedPositive(_ poly: [Offset]) -> [Offset] {
        var area = 0.0
        for i in 0..<poly.count {
            let a = poly[i], b = poly[(i + 1) % poly.count]
            area += a.dx * b.dy - b.dx * a.dy
        }
        return area < 0 ? poly.reversed() : poly
    }
}
