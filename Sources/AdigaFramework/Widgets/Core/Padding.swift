import AdigaFoundation

/// Insets its child by `padding` (Flutter's Padding).
///
/// For insets by reading order, use `DirectionalPadding`.
public struct Padding: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The insets around the child.
    public var padding: EdgeInsets
    /// The child, or nil for a box of just the inset size.
    public var child: (any Widget)?

    /// Creates a padding widget.
    public init(key: Key? = nil, padding: EdgeInsets, child: (any Widget)? = nil) {
        self.key = key
        self.padding = padding
        self.child = child
    }

    /// Creates a `RenderPadding` with this widget's insets.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderPadding(padding: padding)
    }

    /// Pushes the insets into an existing `RenderPadding`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderPadding)?.padding = padding
    }
}
