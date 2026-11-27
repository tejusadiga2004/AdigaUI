import AdigaFoundation

/// Lets its child be drawn but not hit. While `ignoring` is true, pointer events pass this box as if it were not
/// there, so the widgets behind it receive them (Flutter's RenderIgnorePointer). Painting and layout are unchanged.
public final class RenderIgnorePointer: RenderProxyBox {
    /// `true` to let pointer events pass through this box and its child.
    public var ignoring: Bool

    /// Creates a box that ignores pointers when `ignoring` is true, with an optional child.
    public init(ignoring: Bool, child: RenderBox? = nil) {
        self.ignoring = ignoring
        super.init()
        self.child = child
    }

    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        if ignoring {
            return false
        }
        return super.hitTest(&result, position: position)
    }
}
