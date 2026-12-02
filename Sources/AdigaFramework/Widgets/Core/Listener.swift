import AdigaFoundation
import AdigaPlatform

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
    /// Called once when a tap wins, with where it landed in this widget's coordinates.
    public var onTapAt: (@MainActor (Offset) -> Void)?
    /// Called when the right button is released on this widget. The innermost widget with this handler gets it, so a
    /// context menu opens once. Secondary presses never start a tap or a drag.
    public var onSecondaryTap: (@MainActor () -> Void)?
    /// Called with the vertical movement in logical points once a drag that started here begins. The first call
    /// carries the whole distance moved so far.
    public var onVerticalDragUpdate: (@MainActor (Double) -> Void)?
    /// Called once when a vertical drag that started here ends.
    public var onVerticalDragEnd: (@MainActor () -> Void)?
    /// Called with the horizontal movement in logical points once a horizontal drag that started here begins. The
    /// first call carries the whole distance moved so far. Use it for sliders and other horizontal controls.
    public var onHorizontalDragUpdate: (@MainActor (Double) -> Void)?
    /// Called once when a horizontal drag that started here ends.
    public var onHorizontalDragEnd: (@MainActor () -> Void)?
    /// Called with the window position when the right button is released here. Like `onSecondaryTap`, the innermost
    /// widget with this handler gets it. Use the position to open a context menu at the pointer.
    public var onSecondaryTapAt: (@MainActor (Offset) -> Void)?
    /// Called once when a long press that started here wins: the pointer stays down, still, for about half a second.
    public var onLongPress: (@MainActor () -> Void)?
    /// Called once when two taps close together land here. While it is set, a single tap waits about 300 ms before
    /// `onTap` fires.
    public var onDoubleTap: (@MainActor () -> Void)?
    /// Called for each trackpad pinch step here, with the change in scale as a fraction.
    public var onMagnify: (@MainActor (Double) -> Void)?
    /// Called when the pointer moves onto this widget with no button down.
    public var onHoverEnter: (@MainActor () -> Void)?
    /// Called when the pointer moves off this widget, or leaves the window.
    public var onHoverExit: (@MainActor () -> Void)?
    /// The cursor shown while the pointer is over this widget, if the host can set cursors.
    public var hoverCursor: CursorShape?
    /// The child, or nil for an empty hit area.
    public var child: (any Widget)?

    /// Creates a listener widget.
    public init(
        key: Key? = nil,
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onTapAt: (@MainActor (Offset) -> Void)? = nil,
        onSecondaryTap: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onHorizontalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onHorizontalDragEnd: (@MainActor () -> Void)? = nil,
        onSecondaryTapAt: (@MainActor (Offset) -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil,
        onMagnify: (@MainActor (Double) -> Void)? = nil,
        onHoverEnter: (@MainActor () -> Void)? = nil,
        onHoverExit: (@MainActor () -> Void)? = nil,
        hoverCursor: CursorShape? = nil,
        child: (any Widget)? = nil
    ) {
        self.onHorizontalDragUpdate = onHorizontalDragUpdate
        self.onHorizontalDragEnd = onHorizontalDragEnd
        self.onSecondaryTapAt = onSecondaryTapAt
        self.onHoverEnter = onHoverEnter
        self.onHoverExit = onHoverExit
        self.hoverCursor = hoverCursor
        self.key = key
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
        self.onTap = onTap
        self.onTapAt = onTapAt
        self.onSecondaryTap = onSecondaryTap
        self.onVerticalDragUpdate = onVerticalDragUpdate
        self.onVerticalDragEnd = onVerticalDragEnd
        self.onLongPress = onLongPress
        self.onDoubleTap = onDoubleTap
        self.onMagnify = onMagnify
        self.child = child
    }

    /// Creates a `RenderPointerListener` with these handlers.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        let listener = RenderPointerListener(
            onPointerDown: onPointerDown,
            onScroll: onScroll,
            onTap: onTap,
            onVerticalDragUpdate: onVerticalDragUpdate,
            onVerticalDragEnd: onVerticalDragEnd,
            onLongPress: onLongPress,
            onDoubleTap: onDoubleTap,
            onMagnify: onMagnify,
            onHoverEnter: onHoverEnter,
            onHoverExit: onHoverExit,
            hoverCursor: hoverCursor)
        listener.onSecondaryTap = onSecondaryTap
        listener.onTapAt = onTapAt
        listener.onHorizontalDragUpdate = onHorizontalDragUpdate
        listener.onHorizontalDragEnd = onHorizontalDragEnd
        listener.onSecondaryTapAt = onSecondaryTapAt
        return listener
    }

    /// Replaces the handlers on an existing `RenderPointerListener`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let listener = renderObject as? RenderPointerListener else { return }
        listener.onPointerDown = onPointerDown
        listener.onScroll = onScroll
        listener.onTap = onTap
        listener.onTapAt = onTapAt
        listener.onSecondaryTap = onSecondaryTap
        listener.onVerticalDragUpdate = onVerticalDragUpdate
        listener.onVerticalDragEnd = onVerticalDragEnd
        listener.onHorizontalDragUpdate = onHorizontalDragUpdate
        listener.onHorizontalDragEnd = onHorizontalDragEnd
        listener.onSecondaryTapAt = onSecondaryTapAt
        listener.onLongPress = onLongPress
        listener.onDoubleTap = onDoubleTap
        listener.onMagnify = onMagnify
        listener.onHoverEnter = onHoverEnter
        listener.onHoverExit = onHoverExit
        listener.hoverCursor = hoverCursor
    }
}
