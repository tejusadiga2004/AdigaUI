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
import AdigaRenderer

/// A clip region in device coordinates.
enum ClipShape {
    case rect(Rect)
    case rrect(RRect)
    case path(polygons: [[Offset]], evenOdd: Bool)

    func contains(_ p: Offset) -> Bool {
        switch self {
        case .rect(let r): return r.contains(p)
        case .rrect(let rr): return rr.contains(p)
        case .path(let polygons, let evenOdd):
            return PolygonGeometry.contains(polygons, point: p, evenOdd: evenOdd)
        }
    }
}

/// Scanline polygon filler. Winding rule is nonzero unless `evenOdd` is set.
/// Anti-aliasing: 4 sub-scanlines per pixel with exact horizontal span coverage.
/// Without anti-aliasing: one sample per pixel at its center.
enum Rasterizer {
    static func fill(
        polygons: [[Offset]],
        color: Color,
        antiAlias: Bool,
        clips: [ClipShape],
        evenOdd: Bool = false,
        shader: Shader? = nil,
        shaderInverse: Matrix4? = nil,
        blendMode: BlendMode = .srcOver,
        into fb: inout Framebuffer
    ) {
        guard color.alpha > 0 || shader != nil || blendMode == .clear else { return }
        let valid = polygons.filter { $0.count >= 3 }
        guard !valid.isEmpty, let bounds = PolygonGeometry.bounds(valid) else { return }

        // Clamp to the framebuffer before converting to Int to avoid overflow on huge coordinates.
        let w = Double(fb.width), h = Double(fb.height)
        let xStart = Int(Swift.max(0, Swift.min(w, bounds.left.rounded(.down))))
        let xEnd = Int(Swift.max(0, Swift.min(w, bounds.right.rounded(.up))))
        let yStart = Int(Swift.max(0, Swift.min(h, bounds.top.rounded(.down))))
        let yEnd = Int(Swift.max(0, Swift.min(h, bounds.bottom.rounded(.up))))
        guard xStart < xEnd, yStart < yEnd else { return }

        let samples = antiAlias ? 4 : 1
        let sampleWeight = 1.0 / Double(samples)
        let spanCount = xEnd - xStart
        var coverage = [Double](repeating: 0, count: spanCount)
        var crossings: [(x: Double, winding: Int)] = []
        crossings.reserveCapacity(64)

        for y in yStart..<yEnd {
            for i in 0..<spanCount { coverage[i] = 0 }

            for s in 0..<samples {
                let sy = Double(y) + (Double(s) + 0.5) * sampleWeight
                crossings.removeAll(keepingCapacity: true)

                for poly in valid {
                    let n = poly.count
                    for i in 0..<n {
                        let a = poly[i]
                        let b = poly[(i + 1) % n]
                        if a.dy == b.dy { continue }
                        if (a.dy <= sy && b.dy > sy) || (b.dy <= sy && a.dy > sy) {
                            let t = (sy - a.dy) / (b.dy - a.dy)
                            crossings.append((x: a.dx + t * (b.dx - a.dx), winding: b.dy > a.dy ? 1 : -1))
                        }
                    }
                }
                crossings.sort { $0.x < $1.x }

                var winding = 0
                var parity = 0
                for k in 0..<crossings.count {
                    winding += crossings[k].winding
                    parity ^= 1
                    let inside = evenOdd ? parity == 1 : winding != 0
                    if inside, k + 1 < crossings.count {
                        accumulateSpan(
                            from: crossings[k].x, to: crossings[k + 1].x,
                            xStart: xStart, xEnd: xEnd, weight: sampleWeight,
                            antiAlias: antiAlias, coverage: &coverage)
                    }
                }
            }

            for px in xStart..<xEnd {
                let c = Swift.min(1, coverage[px - xStart])
                guard c > 0 else { continue }
                let center = Offset(dx: Double(px) + 0.5, dy: Double(y) + 0.5)
                if !clips.allSatisfy({ $0.contains(center) }) { continue }
                let base = shader.map { $0.color(at: shaderInverse?.transformPoint(center) ?? center) } ?? color
                if blendMode == .clear {
                    erase(coverage: c, x: px, y: y, into: &fb)
                } else {
                    blend(color: base, coverage: c, x: px, y: y, into: &fb)
                }
            }
        }
    }

    private static func accumulateSpan(
        from xa: Double, to xb: Double,
        xStart: Int, xEnd: Int, weight: Double,
        antiAlias: Bool, coverage: inout [Double]
    ) {
        let lo = Swift.max(xa, Double(xStart))
        let hi = Swift.min(xb, Double(xEnd))
        guard lo < hi else { return }
        if antiAlias {
            let first = Int(lo.rounded(.down))
            let last = Int(hi.rounded(.up)) - 1
            guard first <= last else { return }
            for px in first...last where px >= xStart && px < xEnd {
                let overlap = Swift.min(hi, Double(px + 1)) - Swift.max(lo, Double(px))
                if overlap > 0 { coverage[px - xStart] += overlap * weight }
            }
        } else {
            // A pixel is inside when its center (px + 0.5) lies in [lo, hi).
            let first = Int((lo - 0.5).rounded(.up))
            let last = Int((hi - 0.5).rounded(.up)) - 1
            guard first <= last else { return }
            for px in first...last where px >= xStart && px < xEnd {
                coverage[px - xStart] += weight
            }
        }
    }

    /// Clears a pixel by `coverage`: its alpha drops to `(1 - coverage)` of what it was, so full coverage leaves it
    /// transparent. The colour channels are kept, as they are straight alpha.
    static func erase(coverage: Double, x: Int, y: Int, into fb: inout Framebuffer) {
        let dst = fb.color(x: x, y: y)
        let alpha = dst.opacity * (1 - Swift.min(1, coverage))
        fb.write(
            index: (y * fb.width + x) * 4, red: dst.red, green: dst.green, blue: dst.blue,
            alpha: UInt8(Swift.min(255, Swift.max(0, (alpha * 255).rounded()))))
    }

    /// Source-over compositing of a straight-alpha color, scaled by `coverage`, onto straight-alpha RGBA8.
    static func blend(color: Color, coverage: Double, x: Int, y: Int, into fb: inout Framebuffer) {
        let sa = color.opacity * coverage
        guard sa > 0 else { return }
        let index = (y * fb.width + x) * 4
        let dst = fb.color(x: x, y: y)
        let da = dst.opacity
        let outA = sa + da * (1 - sa)
        guard outA > 0 else { return }
        func channel(_ src: UInt8, _ dstValue: UInt8) -> UInt8 {
            let sc = Double(src) / 255
            let dc = Double(dstValue) / 255
            let oc = (sc * sa + dc * da * (1 - sa)) / outA
            return UInt8(Swift.min(255, Swift.max(0, (oc * 255).rounded())))
        }
        fb.write(
            index: index,
            red: channel(color.red, dst.red),
            green: channel(color.green, dst.green),
            blue: channel(color.blue, dst.blue),
            alpha: UInt8(Swift.min(255, Swift.max(0, (outA * 255).rounded())))
        )
    }
}
