import AdigaFoundation

/// Fills its area with `color` behind its child (Flutter's ColoredBox).
public struct ColoredBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The fill color.
    public var color: Color
    /// The child, or nil for a plain colored area.
    public var child: (any Widget)?

    /// Creates a colored box widget.
    public init(key: Key? = nil, color: Color, child: (any Widget)? = nil) {
        self.key = key
        self.color = color
        self.child = child
    }

    /// Creates a `RenderColoredBox` with this color.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderColoredBox(color: color)
    }

    /// Pushes the color into an existing `RenderColoredBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderColoredBox)?.color = color
    }
}
