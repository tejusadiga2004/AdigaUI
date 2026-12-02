import AdigaFoundation

/// One recorded drawing operation. A `Picture` is a flat list of these (a display list).
public enum DrawCommand: Hashable, Sendable {
    case save
    case restore
    case translate(Offset)
    case clipRect(Rect)
    case clipRRect(RRect)
    case drawColor(Color)
    case drawRect(Rect, Paint)
    case drawRRect(RRect, Paint)
    case drawPath(Path, Paint)
    /// Starts an offscreen layer; the matching `restore` composites it back with `effects`.
    case saveLayer(LayerEffects)
    case clipPath(Path)
    /// Post-multiplies the current matrix: points drawn after this are transformed by `matrix` first.
    case transform(Matrix4)
    /// Draws `image` stretched over the destination rectangle, given in the current local coordinates.
    case drawImage(RasterImage, Rect)
    /// Draws `image` stretched over `tile`, repeated as `repeat` allows, and painted only inside `area`. Both rectangles
    /// are in the current local coordinates. Filtering follows `quality`. Only the Skia backend repeats and filters.
    case drawImageTiled(RasterImage, tile: Rect, area: Rect, repetition: ImageRepeat, quality: ImageFilterQuality)
    /// Fills the path with `shadow.color`, moved by `shadow.offset`, and blurred with a Gaussian sigma of
    /// `shadow.blurRadius / 2` (0 means no blur). The path itself is not drawn.
    case drawShadow(Path, Shadow)
    /// Draws laid-out text with its top-left corner at the current origin. Backends without a font engine skip it.
    case drawText(TextRun)
}

/// An immutable, recorded sequence of drawing commands.
public struct Picture: Hashable, Sendable {
    public let commands: [DrawCommand]

    public init(commands: [DrawCommand]) {
        self.commands = commands
    }

    public var isEmpty: Bool { commands.isEmpty }
}

/// Records drawing commands into a `Picture`. Call `finish()` to get the picture.
/// Unbalanced `save` calls are closed automatically by `finish()`.
public struct Canvas: Sendable {
    public private(set) var commands: [DrawCommand] = []
    private var saveDepth = 0

    public init() {}

    public mutating func save() {
        commands.append(.save)
        saveDepth += 1
    }

    /// Ignored when there is no matching `save`.
    public mutating func restore() {
        guard saveDepth > 0 else { return }
        saveDepth -= 1
        commands.append(.restore)
    }

    public mutating func saveLayer(_ effects: LayerEffects = LayerEffects()) {
        commands.append(.saveLayer(effects))
        saveDepth += 1
    }

    public mutating func clipPath(_ path: Path) {
        commands.append(.clipPath(path))
    }

    public mutating func transform(_ matrix: Matrix4) {
        commands.append(.transform(matrix))
    }

    public mutating func translate(_ offset: Offset) {
        commands.append(.translate(offset))
    }

    public mutating func clipRect(_ rect: Rect) {
        commands.append(.clipRect(rect))
    }

    public mutating func clipRRect(_ rrect: RRect) {
        commands.append(.clipRRect(rrect))
    }

    public mutating func drawColor(_ color: Color) {
        commands.append(.drawColor(color))
    }

    public mutating func drawRect(_ rect: Rect, _ paint: Paint) {
        commands.append(.drawRect(rect, paint))
    }

    public mutating func drawRRect(_ rrect: RRect, _ paint: Paint) {
        commands.append(.drawRRect(rrect, paint))
    }

    public mutating func drawPath(_ path: Path, _ paint: Paint) {
        commands.append(.drawPath(path, paint))
    }

    /// Draws `image` stretched over `rect` (current local coordinates). Sampling is nearest-neighbour.
    public mutating func drawImage(_ image: RasterImage, in rect: Rect) {
        commands.append(.drawImage(image, rect))
    }

    /// Draws `image` stretched over `tile` and repeated inside `area`, sampled with `quality`. See `DrawCommand`.
    public mutating func drawImageTiled(
        _ image: RasterImage, tile: Rect, area: Rect, repetition: ImageRepeat, quality: ImageFilterQuality
    ) {
        commands.append(.drawImageTiled(image, tile: tile, area: area, repetition: repetition, quality: quality))
    }

    /// Records a shadow of `path`: filled with `shadow.color`, moved by `shadow.offset` and blurred with
    /// sigma `shadow.blurRadius / 2`. The path itself is not drawn. Backends may ignore the blur.
    public mutating func drawShadow(_ path: Path, _ shadow: Shadow) {
        commands.append(.drawShadow(path, shadow))
    }

    /// Draws laid-out text with its top-left corner at the current origin.
    public mutating func drawText(_ run: TextRun) {
        commands.append(.drawText(run))
    }

    public mutating func drawLine(from a: Offset, to b: Offset, _ paint: Paint) {
        var path = Path()
        path.moveTo(a)
        path.lineTo(b)
        commands.append(.drawPath(path, paint))
    }

    /// Appends an already-recorded picture.
    public mutating func draw(_ picture: Picture) {
        commands.append(contentsOf: picture.commands)
    }

    public mutating func finish() -> Picture {
        while saveDepth > 0 {
            restore()
        }
        return Picture(commands: commands)
    }
}

extension Picture {
    /// Conservative device-space bounds of what the picture draws. Honors transforms and layer nesting.
    /// Excludes `drawColor` (unbounded) and does not intersect with clips. Nil when nothing bounded is drawn.
    public var bounds: Rect? {
        var matrices: [Matrix4] = [.identity]
        var result: Rect?
        func add(_ rect: Rect) {
            result = result.map { $0.union(rect) } ?? rect
        }
        func deviceBounds(_ local: Rect, _ matrix: Matrix4, _ inflate: Double) -> Rect {
            matrix.transformRect(local.inflated(by: inflate))
        }
        for command in commands {
            let top = matrices.count - 1
            switch command {
            case .save, .saveLayer:
                matrices.append(matrices[top])
            case .restore:
                if matrices.count > 1 { matrices.removeLast() }
            case .translate(let offset):
                matrices[top] = matrices[top] * Matrix4.translation(offset.dx, offset.dy)
            case .transform(let m):
                matrices[top] = matrices[top] * m
            case .drawRect(let rect, let paint):
                add(deviceBounds(rect, matrices[top], paint.style == .stroke ? paint.strokeWidth / 2 : 0))
            case .drawRRect(let rrect, let paint):
                add(deviceBounds(rrect.rect, matrices[top], paint.style == .stroke ? paint.strokeWidth / 2 : 0))
            case .drawPath(let path, let paint):
                if let b = path.bounds {
                    add(deviceBounds(b, matrices[top], paint.style == .stroke ? paint.strokeWidth / 2 : 0))
                }
            case .drawImage(_, let rect):
                add(deviceBounds(rect, matrices[top], 0))
            case .drawImageTiled(_, _, let area, _, _):
                add(deviceBounds(area, matrices[top], 0))
            case .drawShadow(let path, let shadow):
                if let b = path.bounds {
                    // The blur reaches 3 sigma past the moved shape on each side.
                    let margin = 3 * (shadow.blurRadius / 2)
                    add(deviceBounds(b.translated(by: shadow.offset), matrices[top], margin))
                }
            case .drawText(let run):
                let local = Rect.fromOriginSize(.zero, Size(width: run.width, height: run.height))
                add(deviceBounds(local, matrices[top], 0))
            case .drawColor, .clipRect, .clipRRect, .clipPath:
                break
            }
        }
        return result
    }

    /// One command per line, indented by layer depth. Intended for tests and debugging, not a stable format.
    public func dump() -> String {
        var depth = 0
        var lines: [String] = []
        for command in commands {
            if case .restore = command { depth = Swift.max(0, depth - 1) }
            lines.append(String(repeating: "  ", count: depth) + String(describing: command))
            switch command {
            case .save, .saveLayer: depth += 1
            default: break
            }
        }
        return lines.joined(separator: "\n")
    }
}
