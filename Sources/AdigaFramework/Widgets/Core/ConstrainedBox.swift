import AdigaFoundation

/// Applies extra `constraints` to its child, clamped into the parent's (Flutter's ConstrainedBox).
///
/// Use `SizedBox` for the common case of a fixed width and height.
public struct ConstrainedBox: SingleChildRenderObjectWidget {
    /// Identity among siblings.
    public var key: Key?
    /// Constraints added on top of the parent's.
    public var constraints: BoxConstraints
    /// The child, or nil for an empty box.
    public var child: (any Widget)?

    /// Creates a constrained box widget.
    public init(key: Key? = nil, constraints: BoxConstraints, child: (any Widget)? = nil) {
        self.key = key
        self.constraints = constraints
        self.child = child
    }

    /// Creates a `RenderConstrainedBox` with these constraints.
    public func createRenderObject(context: any BuildContext) -> RenderObject {
        RenderConstrainedBox(additionalConstraints: constraints)
    }

    /// Pushes the constraints into an existing `RenderConstrainedBox`.
    public func updateRenderObject(context: any BuildContext, renderObject: RenderObject) {
        (renderObject as? RenderConstrainedBox)?.additionalConstraints = constraints
    }
}
