import AdigaFoundation

/// Stops pointer events from reaching its child while `ignoring` is true. The child is still drawn (Flutter's
/// IgnorePointer). See `RenderIgnorePointer`.
public struct IgnorePointer: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// `true` to stop pointer events reaching the child.
    public var ignoring: Bool
    /// The child.
    public var child: (any Widget)?

    /// Creates the widget.
    public init(key: Key? = nil, ignoring: Bool, child: (any Widget)? = nil) {
        self.key = key
        self.ignoring = ignoring
        self.child = child
    }

    /// Creates a `RenderIgnorePointer` with this setting.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderIgnorePointer(ignoring: ignoring)
    }

    /// Pushes the setting into an existing `RenderIgnorePointer`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        guard let box = renderObject as? RenderIgnorePointer else { return }
        box.ignoring = ignoring
    }
}
