import AdigaFoundation
import AdigaGraphics
import AdigaRenderer

#if os(macOS) || os(Windows) || os(Linux)
import CSkia
#endif

/// Skia implementation of `RenderBackend` (Design §8), built on the CSkia C shim (ADR 0001).
/// Swift never sees Skia types: every call goes through `adiga_skia.h`.
///
/// M1 scope (native): save/restore, translate, transform (2D affine part of the matrix), rect/rrect/path clips
/// (hard edges, matching the software backend's center sampling), drawColor, drawRect/drawRRect/drawPath as
/// fill or stroke with color alpha, anti-aliasing, stroke cap and join, linear, radial and sweep gradient shaders,
/// and saveLayer with `opacity`, an optional grayscale or modulate color filter, and an optional blur image filter.
/// Shadows (`drawShadow`) fill the path, offset it, and are blurred with Skia's mask filter (sigma is `blurRadius / 2`).
///
/// Skipped (recorded, not drawn or not applied):
/// - `LayerEffects.backdropFilter`: not applied.
/// - Perspective terms of `transform` commands: only the 2D affine part is applied.
///
/// Platforms: Skia is linked on macOS and Windows (raster path). On other platforms `render(_:into:)` leaves the
/// framebuffer unchanged.
public struct SkiaBackend: RenderBackend {
    public let name = "skia"

    public init() {}

    /// Measures and draws text with SkParagraph (macOS).
    public var textLayout: any TextLayoutEngine { SkiaTextLayout() }

    #if os(macOS) || os(Windows) || os(Linux)
    public func render(_ picture: Picture, into framebuffer: inout Framebuffer) {
        let width = framebuffer.width
        let height = framebuffer.height
        guard width > 0, height > 0 else { return }
        // Framebuffer exposes its pixels read-only, so draw into a copy and store it back on success.
        var pixels = framebuffer.pixels
        let succeeded = pixels.withUnsafeMutableBufferPointer { buffer -> Bool in
            guard let canvas = adiga_skia_canvas_create(buffer.baseAddress, Int32(width), Int32(height)) else {
                return false
            }
            defer { adiga_skia_canvas_destroy(canvas) }
            for command in picture.commands {
                Self.execute(command, on: canvas)
            }
            return adiga_skia_canvas_flush(canvas) == 0
        }
        if succeeded {
            framebuffer = Framebuffer(width: width, height: height, pixels: pixels)
        }
    }

    /// Draws one command on `canvas`. Shared by the raster path and `SkiaMetalRenderer`, so both backends draw identically.
    static func execute(_ command: DrawCommand, on canvas: OpaquePointer) {
        switch command {
        case .save:
            check(adiga_skia_save(canvas))
        case .restore:
            check(adiga_skia_restore(canvas))
        case .saveLayer(let effects):
            if effects.colorFilter == nil && effects.imageFilter == nil {
                check(adiga_skia_save_layer(canvas, Float(effects.opacity)))
            } else {
                var sigmaX: Float = 0
                var sigmaY: Float = 0
                if case .blur(let sx, let sy)? = effects.imageFilter {
                    sigmaX = Float(sx)
                    sigmaY = Float(sy)
                }
                let opacity = Float(effects.opacity)
                if let matrix = colorMatrix(for: effects.colorFilter) {
                    check(
                        matrix.withUnsafeBufferPointer { buffer in
                            adiga_skia_save_layer_filtered(canvas, opacity, buffer.baseAddress, sigmaX, sigmaY)
                        })
                } else {
                    check(adiga_skia_save_layer_filtered(canvas, opacity, nil, sigmaX, sigmaY))
                }
            }
        case .translate(let offset):
            check(adiga_skia_translate(canvas, Float(offset.dx), Float(offset.dy)))
        case .transform(let m):
            check(
                adiga_skia_concat_affine(
                    canvas,
                    Float(m[0, 0]), Float(m[0, 1]), Float(m[0, 3]),
                    Float(m[1, 0]), Float(m[1, 1]), Float(m[1, 3])))
        case .clipRect(let r):
            check(adiga_skia_clip_rect(canvas, Float(r.left), Float(r.top), Float(r.right), Float(r.bottom)))
        case .clipRRect(let rr):
            let polygons = PolygonArrays(roundedRectPath(rr))
            check(
                polygons.withPointers { points, counts, _, count, pointCount in
                    adiga_skia_clip_polygons(canvas, points, counts, count, pointCount, 0)
                })
        case .clipPath(let path):
            let polygons = PolygonArrays(path)
            check(
                polygons.withPointers { points, counts, _, count, pointCount in
                    adiga_skia_clip_polygons(
                        canvas, points, counts, count, pointCount, path.fillRule == .evenOdd ? 1 : 0)
                })
        case .drawColor(let color):
            check(adiga_skia_draw_color(canvas, color.red, color.green, color.blue, color.alpha))
        case .drawRect(let r, let paint):
            check(
                withCPaint(paint) { cPaint in
                    adiga_skia_draw_rect(canvas, Float(r.left), Float(r.top), Float(r.right), Float(r.bottom), cPaint)
                })
        case .drawRRect(let rr, let paint):
            // Flattened like drawPath, so the geometry matches the software backend's (see `roundedRectPath`).
            let polygons = PolygonArrays(roundedRectPath(rr))
            check(
                withCPaint(paint) { cPaint in
                    polygons.withPointers { points, counts, closed, count, pointCount in
                        adiga_skia_draw_polygons(canvas, points, counts, closed, count, pointCount, 0, cPaint)
                    }
                })
        case .drawPath(let path, let paint):
            let polygons = PolygonArrays(path)
            check(
                withCPaint(paint) { cPaint in
                    polygons.withPointers { points, counts, closed, count, pointCount in
                        adiga_skia_draw_polygons(
                            canvas, points, counts, closed, count, pointCount,
                            path.fillRule == .evenOdd ? 1 : 0, cPaint)
                    }
                })
        case .drawShadow(let path, let shadow):
            // Filled, offset and blurred by the shim. Sigma is half the blur radius, as in the software backend.
            let polygons = PolygonArrays(path)
            check(
                polygons.withPointers { points, counts, closed, count, pointCount in
                    adiga_skia_draw_shadow(
                        canvas, points, counts, closed, count, pointCount,
                        path.fillRule == .evenOdd ? 1 : 0,
                        shadow.color.red, shadow.color.green, shadow.color.blue, shadow.color.alpha,
                        Float(shadow.offset.dx), Float(shadow.offset.dy), Float(shadow.blurRadius / 2))
                })
        case .drawText(let run):
            // Text is laid out and drawn by SkParagraph. A rejected call draws nothing for this run.
            SkiaText.draw(run, on: canvas)
        case .drawImageTiled(let image, let tile, let area, let repeatMode, let quality):
            guard image.width > 0, image.height > 0, tile.width > 0, tile.height > 0, area.width > 0, area.height > 0
            else { return }
            check(
                image.rgba.withUnsafeBufferPointer { buffer in
                    adiga_skia_draw_image_tiled(
                        canvas, buffer.baseAddress, buffer.count,
                        Int32(image.width), Int32(image.height),
                        Float(tile.left), Float(tile.top), Float(tile.right), Float(tile.bottom),
                        Float(area.left), Float(area.top), Float(area.right), Float(area.bottom),
                        repeatMode.repeatsX ? 1 : 0, repeatMode.repeatsY ? 1 : 0, quality.skiaCode)
                })
        case .drawImage(let image, let rect):
            // Nearest-neighbour, not anti-aliased, matching the software backend. The shim copies the pixels, so the
            // buffer pointer is only used inside this closure.
            guard image.width > 0, image.height > 0, rect.width > 0, rect.height > 0 else { return }
            check(
                image.rgba.withUnsafeBufferPointer { buffer in
                    adiga_skia_draw_image(
                        canvas, buffer.baseAddress, buffer.count,
                        Int32(image.width), Int32(image.height),
                        Float(rect.left), Float(rect.top), Float(rect.right), Float(rect.bottom))
                })
        }
    }

    /// Returns `code` unchanged. Debug builds assert that the shim call succeeded, so a rejected call (a malformed
    /// path or paint) fails loudly in tests. Release builds keep drawing the rest of the picture, as before.
    @discardableResult
    private static func check(_ code: Int32, _ operation: StaticString = #function) -> Int32 {
        assert(code == 0, "CSkia call \(operation) returned \(code)")
        return code
    }

    /// Rounded rectangles are flattened in Swift, like every other path, instead of using Skia's native
    /// rrect geometry. Skia's conic corners gave noticeably different edge coverage (up to 57 levels on an
    /// 8-bit channel in the M1 probe), and the software backend's flattened outline matches the analytic coverage.
    private static func roundedRectPath(_ rr: RRect) -> Path {
        var path = Path()
        path.addRRect(rr)
        return path
    }

    /// Converts `paint` to the C struct and runs `body`. The gradient arrays live only inside this call.
    @discardableResult
    private static func withCPaint(_ paint: Paint, _ body: (UnsafePointer<adiga_skia_paint>) -> Int32) -> Int32 {
        var cPaint = adiga_skia_paint()
        cPaint.red = paint.color.red
        cPaint.green = paint.color.green
        cPaint.blue = paint.color.blue
        cPaint.alpha = paint.color.alpha
        cPaint.style = Int32(paint.style == .stroke ? ADIGA_SKIA_STYLE_STROKE : ADIGA_SKIA_STYLE_FILL)
        cPaint.stroke_width = Float(paint.strokeWidth)
        switch paint.strokeCap {
        case .butt: cPaint.cap = Int32(ADIGA_SKIA_CAP_BUTT)
        case .round: cPaint.cap = Int32(ADIGA_SKIA_CAP_ROUND)
        case .square: cPaint.cap = Int32(ADIGA_SKIA_CAP_SQUARE)
        }
        switch paint.strokeJoin {
        case .miter: cPaint.join = Int32(ADIGA_SKIA_JOIN_MITER)
        case .round: cPaint.join = Int32(ADIGA_SKIA_JOIN_ROUND)
        case .bevel: cPaint.join = Int32(ADIGA_SKIA_JOIN_BEVEL)
        }
        cPaint.anti_alias = paint.isAntiAlias ? 1 : 0
        cPaint.blend_mode = Int32(paint.blendMode == .clear ? ADIGA_SKIA_BLEND_CLEAR : ADIGA_SKIA_BLEND_SRC_OVER)
        cPaint.shader = Int32(ADIGA_SKIA_SHADER_NONE)

        guard let shader = paint.shader else {
            return withUnsafePointer(to: cPaint) { body($0) }
        }
        let colors: [Color]
        let stops: [Double]
        switch shader {
        case .linearGradient(_, _, let c, let s, _),
            .radialGradient(_, _, let c, let s, _),
            .sweepGradient(_, _, _, let c, let s):
            colors = c
            stops = s
        }
        var rgba: [UInt8] = []
        rgba.reserveCapacity(colors.count * 4)
        for c in colors {
            rgba += [c.red, c.green, c.blue, c.alpha]
        }
        let positions = stops.map { Float($0) }
        switch shader {
        case .linearGradient(let from, let to, _, _, let tile):
            cPaint.shader = Int32(ADIGA_SKIA_SHADER_LINEAR)
            cPaint.from_x = Float(from.dx)
            cPaint.from_y = Float(from.dy)
            cPaint.to_x = Float(to.dx)
            cPaint.to_y = Float(to.dy)
            cPaint.tile_mode = cTileMode(tile)
        case .radialGradient(let center, let radius, _, _, let tile):
            cPaint.shader = Int32(ADIGA_SKIA_SHADER_RADIAL)
            cPaint.from_x = Float(center.dx)
            cPaint.from_y = Float(center.dy)
            cPaint.radius = Float(radius)
            cPaint.tile_mode = cTileMode(tile)
        case .sweepGradient(let center, let startAngle, let endAngle, _, _):
            // Angles stay in radians here; the C shim converts them to Skia's degrees. Sweep is always clamped.
            cPaint.shader = Int32(ADIGA_SKIA_SHADER_SWEEP)
            cPaint.from_x = Float(center.dx)
            cPaint.from_y = Float(center.dy)
            cPaint.start_angle = Float(startAngle)
            cPaint.end_angle = Float(endAngle)
            cPaint.tile_mode = Int32(ADIGA_SKIA_TILE_CLAMP)
        }
        cPaint.gradient_count = Int32(colors.count)
        cPaint.gradient_colors_length = Int32(rgba.count)
        cPaint.gradient_stops_length = Int32(positions.count)
        return rgba.withUnsafeBufferPointer { colorBuffer in
            positions.withUnsafeBufferPointer { stopBuffer -> Int32 in
                cPaint.gradient_colors = colorBuffer.baseAddress
                cPaint.gradient_stops = stopBuffer.baseAddress
                return withUnsafePointer(to: cPaint) { body($0) }
            }
        }
    }

    private static func cTileMode(_ tile: TileMode) -> Int32 {
        switch tile {
        case .clamp: return Int32(ADIGA_SKIA_TILE_CLAMP)
        case .repeated: return Int32(ADIGA_SKIA_TILE_REPEAT)
        case .mirror: return Int32(ADIGA_SKIA_TILE_MIRROR)
        }
    }

    /// Row-major 4x5 color matrix (SkColorMatrix order) for `filter`, or nil when there is no color filter.
    /// `.modulate` scales each channel by the color's channel / 255. `.grayscale` uses the Rec. 709 weights of
    /// `ColorFilter.grayscale` (0.2126, 0.7152, 0.0722) on each color row, and passes alpha through.
    private static func colorMatrix(for filter: ColorFilter?) -> [Float]? {
        switch filter {
        case .none:
            return nil
        case .some(.modulate(let m)):
            return [
                Float(m.red) / 255, 0, 0, 0, 0,
                0, Float(m.green) / 255, 0, 0, 0,
                0, 0, Float(m.blue) / 255, 0, 0,
                0, 0, 0, Float(m.alpha) / 255, 0,
            ]
        case .some(.grayscale):
            return [
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0.2126, 0.7152, 0.0722, 0, 0,
                0, 0, 0, 1, 0,
            ]
        case .some(.matrix(let m)):
            return m.count == 20 ? m.map { Float($0) } : nil
        }
    }

    /// Flattened contours of a path, in the layout the C shim expects.
    private struct PolygonArrays {
        var points: [Float] = []
        var counts: [Int32] = []
        var closed: [Int32] = []

        init(_ path: Path) {
            for line in path.flattened() {
                counts.append(Int32(line.points.count))
                closed.append(line.isClosed ? 1 : 0)
                for p in line.points {
                    points.append(Float(p.dx))
                    points.append(Float(p.dy))
                }
            }
        }

        /// Calls `body` with pointers valid for the call only, plus the contour and point counts the shim validates.
        func withPointers<R>(
            _ body: (UnsafePointer<Float>?, UnsafePointer<Int32>?, UnsafePointer<Int32>?, Int32, Int32) -> R
        ) -> R {
            let pointCount = Int32(points.count / 2)
            return points.withUnsafeBufferPointer { p in
                counts.withUnsafeBufferPointer { c in
                    closed.withUnsafeBufferPointer { cl in
                        body(p.baseAddress, c.baseAddress, cl.baseAddress, Int32(counts.count), pointCount)
                    }
                }
            }
        }
    }
    #else
    /// Skia is not linked on this platform, so nothing is drawn and `framebuffer` is unchanged.
    public func render(_ picture: Picture, into framebuffer: inout Framebuffer) {}
    #endif
}

extension ImageFilterQuality {
    /// The code the shim takes: 0 nearest, 1 linear with mipmaps, 2 cubic.
    var skiaCode: Int32 {
        switch self {
        case .nearest: 0
        case .linear: 1
        case .high: 2
        }
    }
}
