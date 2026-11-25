import AdigaFoundation

/// Reports when the mouse pointer moves onto and off its child, with no button held (Flutter's MouseRegion, hover only).
///
/// `onEnter` runs once when the pointer moves onto the child, and `onExit` runs once when it moves off, or leaves the
/// window. Hover needs the pointer to move; a pointer that stays still inside does not repeat `onEnter`.
/// Setting a cursor shape from a region is not built yet.
public struct MouseRegion: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Called when the pointer moves onto this widget.
    public var onEnter: (@MainActor () -> Void)?
    /// Called when the pointer moves off this widget or leaves the window.
    public var onExit: (@MainActor () -> Void)?
    /// The child that the region covers.
    public var child: (any Widget)?

    /// Creates a region around `child`.
    public init(
        key: Key? = nil,
        onEnter: (@MainActor () -> Void)? = nil,
        onExit: (@MainActor () -> Void)? = nil,
        child: (any Widget)? = nil
    ) {
        self.key = key
        self.onEnter = onEnter
        self.onExit = onExit
        self.child = child
    }

    /// Wraps the child in a `Listener` with these hover handlers.
    public func build(context: any BuildContext) -> any Widget {
        Listener(onHoverEnter: onEnter, onHoverExit: onExit, child: child)
    }
}
