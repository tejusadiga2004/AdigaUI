import AdigaFoundation
import AdigaGraphics

/// Paints its child into a layer with a colour filter and an image filter (Flutter's ColorFiltered and ImageFiltered).
/// The software backend applies the colour filter and ignores the blur; Skia applies both.
public final class RenderFiltered: RenderProxyBox {
    /// The per-pixel colour transform, or nil.
    public var colorFilter: ColorFilter? {
        didSet { if oldValue != colorFilter { markNeedsPaint() } }
    }

    /// The image filter (blur), or nil.
    public var imageFilter: ImageFilter? {
        didSet { if oldValue != imageFilter { markNeedsPaint() } }
    }

    /// Creates a filtered box with an optional child.
    public init(colorFilter: ColorFilter? = nil, imageFilter: ImageFilter? = nil, child: RenderBox? = nil) {
        self.colorFilter = colorFilter
        self.imageFilter = imageFilter
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        guard let child else { return }
        if colorFilter == nil && imageFilter == nil {
            super.paint(into: &canvas, offset: offset)
            return
        }
        canvas.saveLayer(LayerEffects(colorFilter: colorFilter, imageFilter: imageFilter))
        child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        canvas.restore()
    }
}
