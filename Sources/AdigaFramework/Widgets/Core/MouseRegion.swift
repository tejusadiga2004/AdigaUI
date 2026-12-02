import AdigaFoundation
import AdigaPlatform

/// Reports when the mouse pointer moves onto and off its child, with no button held (Flutter's MouseRegion, hover only).
///
/// `onEnter` runs once when the pointer moves onto the child, and `onExit` runs once when it moves off, or leaves the
/// window. After each frame the hover is checked again at the last pointer position, so content that moves under a still pointer also gets enter and exit.
/// The cursor only changes on hosts that can set it (macOS today).
public struct MouseRegion: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called when the pointer moves onto this widget.
    public var onEnter: (@MainActor () -> Void)?
    /// Called when the pointer moves off this widget or leaves the window.
    public var onExit: (@MainActor () -> Void)?
    /// The cursor shown while the pointer is over the region. The innermost region that sets one wins. Nil leaves
    /// the cursor alone.
    public var cursor: CursorShape?
    /// The child that the region covers.
    public var child: (any Widget)?

    /// Creates a region around `child`.
    public init(
        key: Key? = nil,
        onEnter: (@MainActor () -> Void)? = nil,
        onExit: (@MainActor () -> Void)? = nil,
        cursor: CursorShape? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.onEnter = onEnter
        self.onExit = onExit
        self.cursor = cursor
        self.child = child
    }

    /// Wraps the child in a `Listener` with these hover handlers.
    public func build(context: any BuildContext) -> any Widget {
        Listener(onHoverEnter: onEnter, onHoverExit: onExit, hoverCursor: cursor, child: child)
    }
}
