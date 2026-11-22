/// Paints with `painter` under its child, and sizes to the child (Flutter's CustomPaint). See `RenderCustomPaint`.
public struct CustomPaint: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The painter, or nil to paint nothing.
    public var painter: (any CustomPainter)?
    /// The child, or nil to size to the smallest allowed size.
    public var child: (any Widget)?

    /// Creates a custom paint.
    public init(key: Key? = nil, painter: (any CustomPainter)? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.painter = painter
        self.child = child
    }

    /// Creates a `RenderCustomPaint` with this painter.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderCustomPaint(painter: painter)
    }

    /// Replaces the painter on an existing `RenderCustomPaint`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderCustomPaint)?.updatePainter(painter)
    }
}
