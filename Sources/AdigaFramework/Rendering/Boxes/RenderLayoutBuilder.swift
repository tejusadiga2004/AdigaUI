import AdigaFoundation

/// Reports its constraints to `onConstraintsChanged` when layout sees new ones, then lays out its child (Flutter's
/// RenderLayoutBuilder, deferred form). The element rebuilds in the next build phase with the new constraints, so the
/// child for a new size appears one frame later.
public final class RenderLayoutBuilder: RenderProxyBox {
    /// Called during layout when the constraints differ from those last reported.
    /// Layout runs on the main thread, so this is called there.
    public var onConstraintsChanged: ((BoxConstraints) -> Void)?
    private var lastReported: BoxConstraints?

    public override func performLayout(constraints: BoxConstraints) -> Size {
        if lastReported != constraints {
            lastReported = constraints
            onConstraintsChanged?(constraints)
        }
        guard let child else {
            return constraints.constrain(.zero)
        }
        child.layout(constraints, parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        return child.size
    }
}
