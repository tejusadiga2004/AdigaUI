import AdigaFoundation

/// Limits the constraints its child gets only where the parent leaves a dimension unbounded (Flutter's LimitedBox).
/// `Container` uses it so a child-less box expands to the parent's size without becoming infinite. See
/// `RenderLimitedBox`.
public struct LimitedBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The width used when the parent's width is unbounded.
    public var maxWidth: Double
    /// The height used when the parent's height is unbounded.
    public var maxHeight: Double
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates a limited box widget.
    public init(key: Key? = nil, maxWidth: Double = .infinity, maxHeight: Double = .infinity, child: (any Widget)? = nil) {
        self.key = key
        self.maxWidth = maxWidth
        self.maxHeight = maxHeight
        self.child = child
    }

    /// Creates a `RenderLimitedBox` with these limits.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderLimitedBox(maxWidth: maxWidth, maxHeight: maxHeight)
    }

    /// Pushes the limits into an existing `RenderLimitedBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderLimitedBox else { return }
        box.maxWidth = maxWidth
        box.maxHeight = maxHeight
    }
}
