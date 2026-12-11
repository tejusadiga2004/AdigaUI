import AdigaFoundation
import AdigaGraphics

/// Paints its child with `opacity` in a layer (Flutter's RenderOpacity). Zero hides the child, one paints it as is.
public final class RenderOpacity: RenderProxyBox {
    /// The opacity, from 0 (transparent) to 1 (opaque).
    public var opacity: Double {
        didSet {
            if oldValue != opacity {
                markNeedsPaint()
            }
        }
    }

    /// Creates an opacity box with an optional child.
    public init(opacity: Double, child: RenderBox? = nil) {
        precondition((0...1).contains(opacity), "opacity must be between 0 and 1")
        self.opacity = opacity
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard let child else { return }
        if opacity <= 0 { return }
        if opacity >= 1 {
            super.paint(into: &canvas, offset: offset)
            return
        }
        canvas.saveLayer(LayerEffects(opacity: opacity))
        child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        canvas.restore()
    }

    /// A fully transparent box is not painted, so it must not receive pointer hits either. Otherwise a hidden
    /// control inside `Opacity(opacity: 0)` would still act on clicks.
    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        if opacity <= 0 { return false }
        return super.hitTest(&result, position: position)
    }
}

/// Clips its child to its own rectangle (Flutter's RenderClipRect).
public final class RenderClipRect: RenderProxyBox {
    /// Creates a clip box with an optional child.
    public init(child: RenderBox? = nil) {
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.clipRect(Rect.fromOriginSize(offset, size))
        super.paint(into: &canvas, offset: offset)
        canvas.restore()
    }
}

/// Clips its child to its own rectangle with rounded corners of `radius` (Flutter's RenderClipRRect).
public final class RenderClipRRect: RenderProxyBox {
    /// Corner radius in logical points.
    public var radius: Double {
        didSet {
            if oldValue != radius {
                markNeedsPaint()
            }
        }
    }

    /// Creates a rounded clip box with an optional child.
    public init(radius: Double, child: RenderBox? = nil) {
        precondition(radius >= 0, "radius must not be negative")
        self.radius = radius
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.clipRRect(RRect(rect: Rect.fromOriginSize(offset, size), radius: radius))
        super.paint(into: &canvas, offset: offset)
        canvas.restore()
    }
}

/// Paints its child with a matrix applied about its top-left corner (Flutter's RenderTransform).
/// Hit tests use the inverse matrix. A matrix with no inverse hits nothing.
public final class RenderTransform: RenderProxyBox {
    /// The transform, applied to the child in the box's coordinates, about `pivot`.
    public var matrix: Matrix4 {
        didSet {
            if oldValue != matrix {
                markNeedsPaint()
            }
        }
    }

    /// The point the matrix turns or scales about, as an alignment in the box (`.topLeft` is the corner, `.center` the
    /// middle). The matrix is applied as `pivot + matrix * (point - pivot)`.
    public var pivot: Alignment {
        didSet {
            if oldValue != pivot {
                markNeedsPaint()
            }
        }
    }

    /// Creates a transform box with an optional child.
    public init(matrix: Matrix4, pivot: Alignment = .topLeft, child: RenderBox? = nil) {
        self.matrix = matrix
        self.pivot = pivot
        super.init()
        self.child = child
    }

    /// The pivot in the box's coordinates.
    private var pivotPoint: Offset {
        Offset(dx: size.width * (pivot.x + 1) / 2, dy: size.height * (pivot.y + 1) / 2)
    }

    /// The pivot in the box's coordinates, for code that maps points through the transform.
    var pivotOffset: Offset { pivotPoint }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let pivotPoint = pivotPoint
        canvas.save()
        canvas.translate(offset)
        canvas.translate(pivotPoint)
        canvas.transform(matrix)
        canvas.translate(Offset(dx: -pivotPoint.dx, dy: -pivotPoint.dy))
        super.paint(into: &canvas, offset: .zero)
        canvas.restore()
    }

    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard let inverse = matrix.inverted() else { return false }
        let pivotPoint = pivotPoint
        let relative = Offset(dx: position.dx - pivotPoint.dx, dy: position.dy - pivotPoint.dy)
        let local = inverse.transformPoint(relative)
        return super.hitTest(&result, position: Offset(dx: local.dx + pivotPoint.dx, dy: local.dy + pivotPoint.dy))
    }
}

/// Fills its rectangle with a color or gradient, strokes a border, and casts an optional shadow (Flutter's
/// BoxDecoration on a RenderDecoratedBox). Corners are rounded by `cornerRadius`, or by `cornerRadii` per corner. A
/// border is one stroke by `borderWidth` and `borderColor`, or four edges with `sides`; with different edges the corners
/// are square. `paintsForeground` draws the decoration over the child instead of under it.
public final class RenderDecoratedBox: RenderProxyBox {
    /// Fill color, or nil for none. Ignored while `gradient` is set.
    public var color: Color? {
        didSet {
            if oldValue != color {
                markNeedsPaint()
            }
        }
    }

    /// Corner radius in logical points, used for every corner unless `cornerRadii` is set.
    public var cornerRadius: Double {
        didSet {
            if oldValue != cornerRadius {
                markNeedsPaint()
            }
        }
    }

    /// The radius of each corner, or nil to use `cornerRadius` on every corner.
    public var cornerRadii: CornerRadii? {
        didSet {
            if oldValue != cornerRadii {
                markNeedsPaint()
            }
        }
    }

    /// Border width in logical points. Zero draws no border. Used when `sides` is nil.
    public var borderWidth: Double {
        didSet {
            if oldValue != borderWidth {
                markNeedsPaint()
            }
        }
    }

    /// Border color. Used when `sides` is nil.
    public var borderColor: Color {
        didSet {
            if oldValue != borderColor {
                markNeedsPaint()
            }
        }
    }

    /// The four edges of the border, or nil to use `borderWidth` and `borderColor` as one stroke.
    public var sides: BorderSides? {
        didSet {
            if oldValue != sides {
                markNeedsPaint()
            }
        }
    }

    /// A gradient that replaces the fill color, or nil for a solid fill.
    public var gradient: LinearGradient? {
        didSet {
            if oldValue != gradient {
                markNeedsPaint()
            }
        }
    }

    /// A radial gradient that replaces the fill color, used when `gradient` is nil.
    public var radialGradient: RadialGradient? {
        didSet {
            if oldValue != radialGradient {
                markNeedsPaint()
            }
        }
    }

    /// A sweep gradient that replaces the fill color, used when `gradient` and `radialGradient` are nil.
    public var sweepGradient: SweepGradient? {
        didSet {
            if oldValue != sweepGradient {
                markNeedsPaint()
            }
        }
    }

    /// Drop shadow cast by the box's rectangle, or nil for none.
    public var shadow: Shadow? {
        didSet {
            if oldValue != shadow {
                markNeedsPaint()
            }
        }
    }

    /// True to paint the decoration over the child, as a foreground decoration. False paints it under the child.
    public var paintsForeground: Bool {
        didSet {
            if oldValue != paintsForeground {
                markNeedsPaint()
            }
        }
    }

    /// Creates a decorated box with an optional child.
    public init(
        color: Color? = nil,
        cornerRadius: Double = 0,
        borderWidth: Double = 0,
        borderColor: Color = .black,
        shadow: Shadow? = nil,
        cornerRadii: CornerRadii? = nil,
        sides: BorderSides? = nil,
        gradient: LinearGradient? = nil,
        radialGradient: RadialGradient? = nil,
        sweepGradient: SweepGradient? = nil,
        paintsForeground: Bool = false,
        child: RenderBox? = nil
    ) {
        self.color = color
        self.cornerRadius = cornerRadius
        self.cornerRadii = cornerRadii
        self.borderWidth = borderWidth
        self.borderColor = borderColor
        self.sides = sides
        self.gradient = gradient
        self.radialGradient = radialGradient
        self.sweepGradient = sweepGradient
        self.shadow = shadow
        self.paintsForeground = paintsForeground
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        if paintsForeground {
            super.paint(into: &canvas, offset: offset)
            paintDecoration(into: &canvas, offset: offset)
        } else {
            paintDecoration(into: &canvas, offset: offset)
            super.paint(into: &canvas, offset: offset)
        }
    }

    private func paintDecoration(into canvas: inout Canvas, offset: Offset) {
        let rect = Rect.fromOriginSize(offset, size)
        let radii = cornerRadii ?? .all(cornerRadius)
        if let shadow {
            var path = Path()
            path.addRRect(outline(rect, radii))
            canvas.drawShadow(path, shadow)
        }
        if let gradient {
            paintFill(rect, radii, Paint(color: .black, shader: gradient.shader(in: rect)), into: &canvas)
        } else if let radialGradient {
            paintFill(rect, radii, Paint(color: .black, shader: radialGradient.shader(in: rect)), into: &canvas)
        } else if let sweepGradient {
            paintFill(rect, radii, Paint(color: .black, shader: sweepGradient.shader(in: rect)), into: &canvas)
        } else if let color {
            paintFill(rect, radii, Paint(color: color), into: &canvas)
        }
        paintBorder(rect, radii, into: &canvas)
    }

    private func paintFill(_ rect: Rect, _ radii: CornerRadii, _ paint: Paint, into canvas: inout Canvas) {
        if radii.isRounded {
            canvas.drawRRect(outline(rect, radii), paint)
        } else {
            canvas.drawRect(rect, paint)
        }
    }

    private func paintBorder(_ rect: Rect, _ radii: CornerRadii, into canvas: inout Canvas) {
        guard let sides, !sides.isUniform else {
            // One stroke: centered on its path, so the path is inset by half the width to stay inside the box.
            let width = sides?.top.width ?? borderWidth
            guard width > 0 else { return }
            let color = sides?.top.color ?? borderColor
            let inset = width / 2
            canvas.drawRRect(
                outline(rect.inflated(by: -inset), radii.reduced(by: inset)),
                Paint(color: color, style: .stroke, strokeWidth: width))
            return
        }
        // Four edges of different widths or colors: each is a filled band along one side of the box.
        if sides.top.width > 0 {
            canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, rect.width, sides.top.width), Paint(color: sides.top.color))
        }
        if sides.bottom.width > 0 {
            canvas.drawRect(
                Rect.fromLTWH(rect.left, rect.bottom - sides.bottom.width, rect.width, sides.bottom.width),
                Paint(color: sides.bottom.color))
        }
        if sides.left.width > 0 {
            canvas.drawRect(Rect.fromLTWH(rect.left, rect.top, sides.left.width, rect.height), Paint(color: sides.left.color))
        }
        if sides.right.width > 0 {
            canvas.drawRect(
                Rect.fromLTWH(rect.right - sides.right.width, rect.top, sides.right.width, rect.height),
                Paint(color: sides.right.color))
        }
    }

    private func outline(_ rect: Rect, _ radii: CornerRadii) -> RRect {
        RRect(
            rect: rect,
            topLeft: .circular(radii.topLeft), topRight: .circular(radii.topRight),
            bottomRight: .circular(radii.bottomRight), bottomLeft: .circular(radii.bottomLeft))
    }
}

/// Clips its child to `path`, given in the box's coordinates (Flutter's RenderClipPath). Hit tests are not clipped yet.
public final class RenderClipPath: RenderProxyBox {
    /// The clip path, relative to the box's top-left corner.
    public var path: Path {
        didSet {
            if oldValue != path {
                markNeedsPaint()
            }
        }
    }

    /// Creates a path clip with an optional child.
    public init(path: Path, child: RenderBox? = nil) {
        self.path = path
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.translate(offset)
        canvas.clipPath(path)
        super.paint(into: &canvas, offset: .zero)
        canvas.restore()
    }
}

/// Filters what is already painted behind its child (Flutter's RenderBackdropFilter). The filter is recorded in the
/// layer. Backends without backdrop support, such as Skia in M1, draw the child without the filter.
public final class RenderBackdropFilter: RenderProxyBox {
    /// The filter applied to the backdrop.
    public var filter: ImageFilter {
        didSet {
            if oldValue != filter {
                markNeedsPaint()
            }
        }
    }

    /// Creates a backdrop filter with an optional child.
    public init(filter: ImageFilter, child: RenderBox? = nil) {
        self.filter = filter
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.saveLayer(LayerEffects(backdropFilter: filter))
        super.paint(into: &canvas, offset: offset)
        canvas.restore()
    }
}
