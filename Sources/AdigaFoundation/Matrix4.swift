#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#elseif canImport(Musl)
import Musl
#elseif canImport(CRT)
import CRT
#endif

/// A 4x4 transform matrix, stored row-major. Points are treated as (x, y, 0, 1).
public struct Matrix4: Hashable, Sendable {
    public private(set) var elements: [Double]

    public static let identity = Matrix4(elements: [
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1,
    ])

    /// - Precondition: `elements` has exactly 16 values, row-major.
    public init(elements: [Double]) {
        precondition(elements.count == 16, "Matrix4 needs 16 elements")
        self.elements = elements
    }

    public static func translation(_ x: Double, _ y: Double, _ z: Double = 0) -> Matrix4 {
        var m = identity
        m.elements[3] = x
        m.elements[7] = y
        m.elements[11] = z
        return m
    }

    public static func scale(_ x: Double, _ y: Double, _ z: Double = 1) -> Matrix4 {
        var m = identity
        m.elements[0] = x
        m.elements[5] = y
        m.elements[10] = z
        return m
    }

    /// Rotation around the Z axis (in the plane of the screen), counter-clockwise for positive angles in a y-up system.
    public static func rotationZ(_ radians: Double) -> Matrix4 {
        var m = identity
        let c = cos(radians)
        let s = sin(radians)
        m.elements[0] = c
        m.elements[1] = -s
        m.elements[4] = s
        m.elements[5] = c
        return m
    }

    /// True when the 2D part is only a translation (no scale, rotation or skew).
    public var isTranslationOnly: Bool {
        self[0, 0] == 1 && self[1, 1] == 1 && self[0, 1] == 0 && self[1, 0] == 0
    }

    /// True when the 2D part has no rotation or skew, so axis-aligned rectangles stay rectangles.
    public var isAxisAligned: Bool {
        self[0, 1] == 0 && self[1, 0] == 0
    }

    public subscript(row: Int, column: Int) -> Double {
        elements[row * 4 + column]
    }

    public static func * (lhs: Matrix4, rhs: Matrix4) -> Matrix4 {
        var out = [Double](repeating: 0, count: 16)
        for i in 0..<4 {
            for j in 0..<4 {
                var sum = 0.0
                for k in 0..<4 {
                    sum += lhs[i, k] * rhs[k, j]
                }
                out[i * 4 + j] = sum
            }
        }
        return Matrix4(elements: out)
    }

    public func transformPoint(_ p: Offset) -> Offset {
        let x = self[0, 0] * p.dx + self[0, 1] * p.dy + self[0, 3]
        let y = self[1, 0] * p.dx + self[1, 1] * p.dy + self[1, 3]
        let w = self[3, 0] * p.dx + self[3, 1] * p.dy + self[3, 3]
        if w == 0 || w == 1 { return Offset(dx: x, dy: y) }
        return Offset(dx: x / w, dy: y / w)
    }

    /// Bounding box of the transformed corners of `rect`.
    public func transformRect(_ rect: Rect) -> Rect {
        let corners = [
            transformPoint(rect.topLeft), transformPoint(rect.topRight),
            transformPoint(rect.bottomRight), transformPoint(rect.bottomLeft),
        ]
        var minX = corners[0].dx, maxX = corners[0].dx
        var minY = corners[0].dy, maxY = corners[0].dy
        for c in corners.dropFirst() {
            minX = Swift.min(minX, c.dx)
            maxX = Swift.max(maxX, c.dx)
            minY = Swift.min(minY, c.dy)
            maxY = Swift.max(maxY, c.dy)
        }
        return Rect(left: minX, top: minY, right: maxX, bottom: maxY)
    }

    /// Gauss-Jordan inverse with partial pivoting. Returns nil when the matrix is singular.
    public func inverted() -> Matrix4? {
        var a = elements
        var inv = Matrix4.identity.elements
        for col in 0..<4 {
            var pivot = col
            for r in (col + 1)..<4 where Swift.abs(a[r * 4 + col]) > Swift.abs(a[pivot * 4 + col]) {
                pivot = r
            }
            if Swift.abs(a[pivot * 4 + col]) < 1e-12 { return nil }
            if pivot != col {
                for j in 0..<4 {
                    a.swapAt(col * 4 + j, pivot * 4 + j)
                    inv.swapAt(col * 4 + j, pivot * 4 + j)
                }
            }
            let p = a[col * 4 + col]
            for j in 0..<4 {
                a[col * 4 + j] /= p
                inv[col * 4 + j] /= p
            }
            for r in 0..<4 where r != col {
                let factor = a[r * 4 + col]
                if factor != 0 {
                    for j in 0..<4 {
                        a[r * 4 + j] -= factor * a[col * 4 + j]
                        inv[r * 4 + j] -= factor * inv[col * 4 + j]
                    }
                }
            }
        }
        return Matrix4(elements: inv)
    }
}
