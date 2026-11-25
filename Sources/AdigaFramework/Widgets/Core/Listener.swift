import AdigaFoundation

/// Calls `onPointerDown` when a pointer goes down inside it or its child, and `onScroll` for scroll events there
/// (Flutter's Listener, the M1 subset plus wheel and trackpad scrolling).
///
/// Gestures and focus are E13. Scrolling a view is done by giving `onScroll` to a `ScrollController`, for example
/// `Listener(onScroll: { controller.scrollBy(-$0.dy) }, ...)`.
public struct Listener: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called on each pointer-down event that hits this widget.
    public var onPointerDown: (@MainActor () -> Void)?
    /// Called on each scroll event that hits this widget, with the scroll delta in logical points.
    public var onScroll: (@MainActor (Offset) -> Void)?
    /// The child, or nil for an empty hit area.
    public var child: (any Widget)?

    /// Creates a listener widget.
    public init(
        key: Key? = nil,
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
        self.child = child
    }

    /// Creates a `RenderPointerListener` with these handlers.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderPointerListener(onPointerDown: onPointerDown, onScroll: onScroll)
    }

    /// Replaces the handlers on an existing `RenderPointerListener`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let listener = renderObject as? RenderPointerListener else { return }
        listener.onPointerDown = onPointerDown
        listener.onScroll = onScroll
    }
}
