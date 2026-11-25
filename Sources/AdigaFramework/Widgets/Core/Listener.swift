import AdigaFoundation

/// Calls `onPointerDown` when a pointer goes down inside it or its child, and `onScroll` for scroll events there
/// (Flutter's Listener, with taps and vertical drags through a gesture arena).
///
/// A tap and a vertical drag that start on this widget compete in one arena. A drag starts after the pointer moves
/// more than 8 points along y, and its moves keep reaching this widget even when the pointer leaves it. Focus and
/// keyboard shortcuts are E13 S3. Scrolling a view is done by giving `onVerticalDragUpdate` and `onScroll` to a
/// `ScrollController`, for example `Listener(onScroll: { controller.scrollBy(-$0.dy) }, ...)`.
public struct Listener: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called on each pointer-down event that hits this widget.
    public var onPointerDown: (@MainActor () -> Void)?
    /// Called on each scroll event that hits this widget, with the scroll delta in logical points.
    public var onScroll: (@MainActor (Offset) -> Void)?
    /// Called once when a tap that started on this widget wins.
    public var onTap: (@MainActor () -> Void)?
    /// Called with the vertical movement in logical points once a drag that started here begins. The first call
    /// carries the whole distance moved so far.
    public var onVerticalDragUpdate: (@MainActor (Double) -> Void)?
    /// Called once when a vertical drag that started here ends.
    public var onVerticalDragEnd: (@MainActor () -> Void)?
    /// Called once when a long press that started here wins: the pointer stays down, still, for about half a second.
    public var onLongPress: (@MainActor () -> Void)?
    /// The child, or nil for an empty hit area.
    public var child: (any Widget)?

    /// Creates a listener widget.
    public init(
        key: Key? = nil,
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
        self.onTap = onTap
        self.onVerticalDragUpdate = onVerticalDragUpdate
        self.onVerticalDragEnd = onVerticalDragEnd
        self.onLongPress = onLongPress
        self.child = child
    }

    /// Creates a `RenderPointerListener` with these handlers.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderPointerListener(
            onPointerDown: onPointerDown,
            onScroll: onScroll,
            onTap: onTap,
            onVerticalDragUpdate: onVerticalDragUpdate,
            onVerticalDragEnd: onVerticalDragEnd,
            onLongPress: onLongPress)
    }

    /// Replaces the handlers on an existing `RenderPointerListener`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let listener = renderObject as? RenderPointerListener else { return }
        listener.onPointerDown = onPointerDown
        listener.onScroll = onScroll
        listener.onTap = onTap
        listener.onVerticalDragUpdate = onVerticalDragUpdate
        listener.onVerticalDragEnd = onVerticalDragEnd
        listener.onLongPress = onLongPress
    }
}
