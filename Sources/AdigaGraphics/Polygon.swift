import AdigaFoundation

/// Geometry on flattened outlines. Every subpath is treated as closed, as fill does.
public enum PolygonGeometry {
    /// Point-in-polygon test with a rightward ray cast. Nonzero winding by default; even-odd when requested.
    public static func contains(_ polygons: [[Offset]], point p: Offset, evenOdd: Bool) -> Bool {
        var winding = 0
        var crossings = 0
        for poly in polygons where poly.count >= 3 {
            let n = poly.count
            for i in 0..<n {
                let a = poly[i]
                let b = poly[(i + 1) % n]
                if (a.dy <= p.dy && b.dy > p.dy) || (b.dy <= p.dy && a.dy > p.dy) {
                    let x = a.dx + (p.dy - a.dy) * (b.dx - a.dx) / (b.dy - a.dy)
                    if x > p.dx {
                        crossings += 1
                        winding += b.dy > a.dy ? 1 : -1
                    }
                }
            }
        }
        return evenOdd ? crossings % 2 == 1 : winding != 0
    }

    /// Bounding box of all vertices, or nil when there are none.
    public static func bounds(_ polygons: [[Offset]]) -> Rect? {
        var minX = Double.infinity, minY = Double.infinity
        var maxX = -Double.infinity, maxY = -Double.infinity
        for poly in polygons {
            for p in poly {
                minX = Swift.min(minX, p.dx); maxX = Swift.max(maxX, p.dx)
                minY = Swift.min(minY, p.dy); maxY = Swift.max(maxY, p.dy)
            }
        }
        guard minX.isFinite, minY.isFinite else { return nil }
        return Rect(left: minX, top: minY, right: maxX, bottom: maxY)
    }
}
