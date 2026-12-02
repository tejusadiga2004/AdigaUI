import AdigaFoundation

/// Recognises taps, double taps, long presses, vertical drags and trackpad pinches on its child (Flutter's
/// GestureDetector, the subset this framework has).
///
/// It is a `Listener` with named handlers: each handler is optional, and the gestures compete as described on
/// `Listener`. Pinches come from trackpads only; mouse input never reports one, and touch scaling with two fingers is
/// not built yet.
public struct GestureDetector: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called once for a single tap.
    public var onTap: (@MainActor () -> Void)?
    /// Called once for a single tap, with where it landed in this widget's coordinates.
    public var onTapAt: (@MainActor (Offset) -> Void)?
    /// Called when the right button is released here (context menus). See `Listener.onSecondaryTap`.
    public var onSecondaryTap: (@MainActor () -> Void)?
    /// Called once for a double tap. Setting it makes a single tap wait about 300 ms before `onTap` fires.
    public var onDoubleTap: (@MainActor () -> Void)?
    /// Called once when the pointer is held still for about half a second.
    public var onLongPress: (@MainActor () -> Void)?
    /// Called with the vertical movement once a drag starts here. The first call carries the whole distance so far.
    public var onVerticalDragUpdate: (@MainActor (Double) -> Void)?
    /// Called once when a vertical drag that started here ends.
    public var onVerticalDragEnd: (@MainActor () -> Void)?
    /// Called with the horizontal movement once a horizontal drag starts here. The first call carries the whole distance.
    public var onHorizontalDragUpdate: (@MainActor (Double) -> Void)?
    /// Called once when a horizontal drag that started here ends.
    public var onHorizontalDragEnd: (@MainActor () -> Void)?
    /// Called for each trackpad pinch step, with the change in scale as a fraction.
    public var onMagnify: (@MainActor (Double) -> Void)?
    /// The child that receives the gestures.
    public var child: (any Widget)?

    /// Creates a detector around `child`. Every handler is optional.
    public init(
        key: Key? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onTapAt: (@MainActor (Offset) -> Void)? = nil,
        onSecondaryTap: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onHorizontalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onHorizontalDragEnd: (@MainActor () -> Void)? = nil,
        onMagnify: (@MainActor (Double) -> Void)? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.onTap = onTap
        self.onTapAt = onTapAt
        self.onSecondaryTap = onSecondaryTap
        self.onDoubleTap = onDoubleTap
        self.onLongPress = onLongPress
        self.onVerticalDragUpdate = onVerticalDragUpdate
        self.onVerticalDragEnd = onVerticalDragEnd
        self.onHorizontalDragUpdate = onHorizontalDragUpdate
        self.onHorizontalDragEnd = onHorizontalDragEnd
        self.onMagnify = onMagnify
        self.child = child
    }

    /// Wraps the child in a `Listener` with these handlers.
    public func build(context: any BuildContext) -> any Widget {
        Listener(
            onTap: onTap,
            onTapAt: onTapAt,
            onSecondaryTap: onSecondaryTap,
            onVerticalDragUpdate: onVerticalDragUpdate,
            onVerticalDragEnd: onVerticalDragEnd,
            onHorizontalDragUpdate: onHorizontalDragUpdate,
            onHorizontalDragEnd: onHorizontalDragEnd,
            onLongPress: onLongPress,
            onDoubleTap: onDoubleTap,
            onMagnify: onMagnify,
            child: child)
    }
}
