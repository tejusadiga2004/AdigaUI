import AdigaFoundation

/// Gives its child unbounded room along the chosen axes, so the child takes its ideal size there (SwiftUI's
/// `fixedSize`). The box is then as big as the child, within the parent's constraints. A bounded axis that is not
/// fixed passes through unchanged.
public final class RenderFixedSize: RenderProxyBox {
    /// Whether the child takes its ideal width.
    public var horizontal: Bool {
        didSet { if oldValue != horizontal { markNeedsLayout() } }
    }

    /// Whether the child takes its ideal height.
    public var vertical: Bool {
        didSet { if oldValue != vertical { markNeedsLayout() } }
    }

    /// Creates a fixed-size box with an optional child.
    public init(horizontal: Bool = true, vertical: Bool = true, child: RenderBox? = nil) {
        self.horizontal = horizontal
        self.vertical = vertical
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        guard let child else { return constraints.smallest }
        let inner = BoxConstraints(
            minWidth: horizontal ? 0 : constraints.minWidth,
            maxWidth: horizontal ? .infinity : constraints.maxWidth,
            minHeight: vertical ? 0 : constraints.minHeight,
            maxHeight: vertical ? .infinity : constraints.maxHeight)
        child.layout(inner, parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        return constraints.constrain(child.size)
    }
}

/// Places its child so the child's centre is at (`x`, `y`) in this box (SwiftUI's `position`). The box fills the space
/// its parent gives; with unbounded constraints it falls back to its smallest size. The child gets loose constraints.
public final class RenderPositionedAt: RenderProxyBox {
    /// The horizontal position of the child's centre.
    public var x: Double {
        didSet { if oldValue != x { markNeedsLayout() } }
    }

    /// The vertical position of the child's centre.
    public var y: Double {
        didSet { if oldValue != y { markNeedsLayout() } }
    }

    /// Creates a positioned box with an optional child.
    public init(x: Double, y: Double, child: RenderBox? = nil) {
        self.x = x
        self.y = y
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.minWidth
        let height = constraints.hasBoundedHeight ? constraints.maxHeight : constraints.minHeight
        let size = Size(width: width, height: height)
        guard let child else { return size }
        child.layout(constraints.loosened, parentUsesSize: true)
        setBoxOffset(Offset(dx: x - child.size.width / 2, dy: y - child.size.height / 2), for: child)
        return size
    }
}
