/// Calls `onPointerDown` when a pointer goes down inside it or its child (Flutter's Listener, the M1 subset).
///
/// This is the minimal input widget the counter app needs. Gestures, focus and scrolling are E13 and E14.
public struct Listener: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called on each pointer-down event that hits this widget.
    public var onPointerDown: (@MainActor () -> Void)?
    /// The child, or nil for an empty hit area.
    public var child: (any Widget)?

    /// Creates a listener widget.
    public init(key: Key? = nil, onPointerDown: (@MainActor () -> Void)? = nil, child: (any Widget)? = nil) {
        self.key = key
        self.onPointerDown = onPointerDown
        self.child = child
    }

    /// Creates a `RenderPointerListener` with this handler.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderPointerListener(onPointerDown: onPointerDown)
    }

    /// Replaces the handler on an existing `RenderPointerListener`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderPointerListener)?.onPointerDown = onPointerDown
    }
}
