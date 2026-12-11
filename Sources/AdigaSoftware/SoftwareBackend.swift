import AdigaFoundation
import AdigaGraphics
import AdigaRenderer

/// CPU rasterizer. Reference implementation for the `RenderBackend` protocol and the source of golden images.
///
/// M0 scope: affine transforms (translate, scale, rotate, skew), rect/rrect/path clips, fill and stroke
/// for rects, rounded rects and paths, solid colors and gradient shaders, nonzero and even-odd fill rules,
/// source-over blending, anti-aliasing (4 sub-scanlines), and offscreen layers with opacity and color filters.
/// Limits: strokes are built in local space, so non-uniform scale distorts them as a plain transform would;
/// backdrop filters and image filters are ignored; image draws are nearest-neighbour and not anti-aliased;
/// shadows are filled hard-edged and their blur (`Shadow.blurRadius`) is ignored; stroke joins other than round.
public struct SoftwareBackend: RenderBackend {
    public let name = "software"

    public init() {}

    private struct State {
        var matrix: Matrix4
        var clips: [ClipShape]
    }

    public func render(_ picture: Picture, into framebuffer: inout Framebuffer) {
        let bounds = Rect(left: 0, top: 0, right: Double(framebuffer.width), bottom: Double(framebuffer.height))
        Self.run(
            picture.commands, 0..<picture.commands.count,
            state: State(matrix: .identity, clips: [.rect(bounds)]),
            into: &framebuffer)
    }

    /// Executes `commands[range]` starting from `initial`. Nested layers recurse with their own framebuffer.
    private static func run(_ commands: [DrawCommand], _ range: Range<Int>, state initial: State, into fb: inout Framebuffer) {
        var stack = [initial]
        var i = range.lowerBound
        while i < range.upperBound {
            let top = stack.count - 1
            switch commands[i] {
            case .save:
                stack.append(stack[top])
            case .restore:
                if stack.count > 1 { stack.removeLast() }
            case .saveLayer(let effects):
                let end = matchingRestore(commands, from: i + 1, upTo: range.upperBound)
                var layer = Framebuffer(width: fb.width, height: fb.height)
                run(commands, (i + 1)..<end, state: stack[top], into: &layer)
                composite(layer, effects: effects, into: &fb)
                i = end
            case .translate(let offset):
                stack[top].matrix = stack[top].matrix * Matrix4.translation(offset.dx, offset.dy)
            case .transform(let matrix):
                stack[top].matrix = stack[top].matrix * matrix
            case .clipRect(let rect):
                stack[top].clips.append(clipShape(rect: rect, matrix: stack[top].matrix))
            case .clipRRect(let rrect):
                stack[top].clips.append(clipShape(rrect: rrect, matrix: stack[top].matrix))
            case .clipPath(let path):
                let polygons = transformed(path, by: stack[top].matrix)
                stack[top].clips.append(.path(polygons: polygons, evenOdd: path.fillRule == .evenOdd))
            case .drawColor(let color):
                let corners = [fb.bounds.topLeft, fb.bounds.topRight, fb.bounds.bottomRight, fb.bounds.bottomLeft]
                Rasterizer.fill(
                    polygons: [corners], color: color, antiAlias: false,
                    clips: stack[top].clips, into: &fb)
            case .drawRect(let rect, let paint):
                var path = Path()
                path.addRect(rect)
                draw(path, paint: paint, state: stack[top], into: &fb)
            case .drawRRect(let rrect, let paint):
                var path = Path()
                path.addRRect(rrect)
                draw(path, paint: paint, state: stack[top], into: &fb)
            case .drawPath(let path, let paint):
                draw(path, paint: paint, state: stack[top], into: &fb)
            case .drawImage(let image, let rect):
                drawImage(image, in: rect, state: stack[top], into: &fb)
            case .drawImageTiled(let image, let tile, _, _, _):
                // Repeat and filtering are Skia-only. The software backend draws one nearest-neighbour tile.
                drawImage(image, in: tile, state: stack[top], into: &fb)
            case .drawShadow(let path, let shadow):
                drawShadow(path, shadow, state: stack[top], into: &fb)
            case .drawText:
                // No glyph rasterizer here yet: text is laid out by the Skia backend only.
                break
            }
            i += 1
        }
    }

    /// Nearest-neighbour image draw. Each device pixel center is mapped back into the image through the inverse
    /// matrix, so transforms and clips apply. Image edges are not anti-aliased.
    private static func drawImage(_ image: RasterImage, in rect: Rect, state: State, into fb: inout Framebuffer) {
        guard image.width > 0, image.height > 0, rect.width > 0, rect.height > 0 else { return }
        guard let inverse = state.matrix.inverted() else { return }
        let corners = [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft].map {
            state.matrix.transformPoint($0)
        }
        guard let bounds = PolygonGeometry.bounds([corners]) else { return }
        let x0 = Int(Swift.max(0, bounds.left.rounded(.down)))
        let x1 = Int(Swift.min(Double(fb.width), bounds.right.rounded(.up)))
        let y0 = Int(Swift.max(0, bounds.top.rounded(.down)))
        let y1 = Int(Swift.min(Double(fb.height), bounds.bottom.rounded(.up)))
        guard x0 < x1, y0 < y1 else { return }

        for y in y0..<y1 {
            for x in x0..<x1 {
                let center = Offset(dx: Double(x) + 0.5, dy: Double(y) + 0.5)
                let local = inverse.transformPoint(center)
                guard local.dx >= rect.left, local.dx < rect.right, local.dy >= rect.top, local.dy < rect.bottom else {
                    continue
                }
                guard state.clips.allSatisfy({ $0.contains(center) }) else { continue }
                let u: Double = (local.dx - rect.left) / rect.width
                let v: Double = (local.dy - rect.top) / rect.height
                let sx = Swift.min(image.width - 1, Int(u * Double(image.width)))
                let sy = Swift.min(image.height - 1, Int(v * Double(image.height)))
                let i = (sy * image.width + sx) * 4
                let packed: UInt32 = UInt32(image.rgba[i + 3]) << 24
                let withRed: UInt32 = packed | UInt32(image.rgba[i]) << 16
                let withGreen: UInt32 = withRed | UInt32(image.rgba[i + 1]) << 8
                let color = Color(value: withGreen | UInt32(image.rgba[i + 2]))
                Rasterizer.blend(color: color, coverage: 1, x: x, y: y, into: &fb)
            }
        }
    }

    /// Fills the path in `shadow.color`, shifted by `shadow.offset` in local space, with no blur. The shift is
    /// applied through the matrix, so clips and anti-aliasing behave as for an ordinary fill.
    private static func drawShadow(_ path: Path, _ shadow: Shadow, state: State, into fb: inout Framebuffer) {
        var shifted = state
        shifted.matrix = state.matrix * Matrix4.translation(shadow.offset.dx, shadow.offset.dy)
        draw(path, paint: Paint(color: shadow.color), state: shifted, into: &fb)
    }

    /// Index of the `restore` that closes a layer whose body starts at `from`. Returns `upTo` if unbalanced.
    private static func matchingRestore(_ commands: [DrawCommand], from: Int, upTo: Int) -> Int {
        var depth = 1
        var j = from
        while j < upTo {
            switch commands[j] {
            case .save, .saveLayer: depth += 1
            case .restore:
                depth -= 1
                if depth == 0 { return j }
            default: break
            }
            j += 1
        }
        return upTo
    }

    private static func clipShape(rect: Rect, matrix: Matrix4) -> ClipShape {
        if matrix.isAxisAligned {
            return .rect(matrix.transformRect(rect))
        }
        var path = Path()
        path.addRect(rect)
        return .path(polygons: transformed(path, by: matrix), evenOdd: false)
    }

    private static func clipShape(rrect: RRect, matrix: Matrix4) -> ClipShape {
        if matrix.isTranslationOnly {
            return .rrect(rrect.translated(by: Offset(dx: matrix[0, 3], dy: matrix[1, 3])))
        }
        var path = Path()
        path.addRRect(rrect)
        return .path(polygons: transformed(path, by: matrix), evenOdd: false)
    }

    private static func transformed(_ path: Path, by matrix: Matrix4) -> [[Offset]] {
        path.flattened().map { line in line.points.map { matrix.transformPoint($0) } }
    }

    private static func draw(_ path: Path, paint: Paint, state: State, into framebuffer: inout Framebuffer) {
        let lines = path.flattened()
        // Fill treats every subpath as closed. Strokes are built in local space and then transformed.
        let local: [[Offset]]
        switch paint.style {
        case .fill:
            local = lines.map { $0.points }
        case .stroke:
            local = Stroker.polygons(for: lines, paint: paint)
        }
        let polygons = local.map { poly in poly.map { state.matrix.transformPoint($0) } }
        // Shaders are defined in local space: sample them at the local position of each device pixel.
        let shaderInverse = paint.shader == nil ? nil : state.matrix.inverted()
        if paint.shader != nil && shaderInverse == nil { return }
        Rasterizer.fill(
            polygons: polygons, color: paint.color, antiAlias: paint.isAntiAlias,
            clips: state.clips, evenOdd: path.fillRule == .evenOdd,
            shader: paint.shader, shaderInverse: shaderInverse, blendMode: paint.blendMode,
            into: &framebuffer)
    }

    /// Composites a finished layer onto `dst` with the layer's color filter and opacity.
    /// `backdropFilter` and `imageFilter` are not applied here.
    private static func composite(_ layer: Framebuffer, effects: LayerEffects, into dst: inout Framebuffer) {
        for y in 0..<layer.height {
            for x in 0..<layer.width {
                var c = layer.color(x: x, y: y)
                guard c.alpha > 0 else { continue }
                if let filter = effects.colorFilter { c = filter.apply(to: c) }
                Rasterizer.blend(color: c, coverage: effects.opacity, x: x, y: y, into: &dst)
            }
        }
    }
}
