import AdigaFoundation
import AdigaGraphics
import AdigaRenderer

/// CPU rasterizer. Reference implementation for the `RenderBackend` protocol and the source of golden images.
///
/// M0 scope: affine transforms (translate, scale, rotate, skew), rect/rrect/path clips, fill and stroke
/// for rects, rounded rects and paths, solid colors and gradient shaders, nonzero and even-odd fill rules,
/// source-over blending, anti-aliasing (4 sub-scanlines), and offscreen layers with opacity and color filters.
/// Limits: strokes are built in local space, so non-uniform scale distorts them as a plain transform would;
/// backdrop filters and image filters are ignored; image draws are not implemented; stroke joins other than round.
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
            }
            i += 1
        }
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
            shader: paint.shader, shaderInverse: shaderInverse, into: &framebuffer)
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
