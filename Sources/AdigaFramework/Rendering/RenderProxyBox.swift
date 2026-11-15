import AdigaFoundation
import AdigaGraphics

/// A box with at most one child. Without a child it takes the smallest size its constraints allow.
/// Subclasses change the constraints or the painting around the child.
open class RenderProxyBox: RenderBox {
    /// The child, or nil. Setting it drops the old child and adopts the new one.
    public var child: RenderBox? {
        didSet {
            guard oldValue !== child else { return }
            if let oldValue {
                dropChild(oldValue)
            }
            if let child {
                adoptChild(child)
            }
        }
    }

    /// Creates a proxy box with no child.
    public override init() {
        super.init()
    }

    open override func visitChildren(_ visitor: (RenderObject) -> Void) {
        if let child {
            visitor(child)
        }
    }

    /// Sets `child` to the inserted box, detaching it from any previous parent. The index is ignored: a proxy has one slot.
    open override func insertChild(_ child: RenderObject, at index: Int) {
        guard let box = child as? RenderBox else {
            preconditionFailure("RenderProxyBox accepts only RenderBox children, got \(type(of: child))")
        }
        if let previous = box.parent, previous !== self {
            previous.removeChild(box)
        }
        self.child = box
    }

    /// Clears `child` when it is the given child.
    open override func removeChild(_ child: RenderObject) {
        guard self.child === child else { return }
        self.child = nil
    }

    open override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard let child else { return false }
        return child.hitTest(&result, position: position - boxOffset(of: child))
    }

    open override func performLayout(constraints: BoxConstraints) -> Size {
        guard let child else {
            return constraints.smallest
        }
        child.layout(constraints, parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        return child.size
    }

    open override func paint(into canvas: inout Canvas, offset: Offset) {
        if let child {
            child.paintNode(into: &canvas, offset: offset + boxOffset(of: child))
        }
    }
}

/// Fills its size with `color` and paints its child on top. Hit tests as opaque.
public final class RenderColoredBox: RenderProxyBox {
    /// The fill color.
    public var color: Color {
        didSet {
            if oldValue != color {
                markNeedsPaint()
            }
        }
    }

    /// Creates a colored box with an optional child.
    public init(color: Color, child: RenderBox? = nil) {
        self.color = color
        super.init()
        self.child = child
    }

    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.drawRect(Rect.fromOriginSize(offset, size), Paint(color: color))
        super.paint(into: &canvas, offset: offset)
    }

    public override func hitTestSelf(_ position: Offset) -> Bool {
        true
    }
}

/// Insets its child by `padding`. The child is laid out under the constraints minus the insets.
public final class RenderPadding: RenderProxyBox {
    /// The insets around the child.
    public var padding: EdgeInsets {
        didSet {
            if oldValue != padding {
                markNeedsLayout()
            }
        }
    }

    /// Creates a padding box with an optional child.
    public init(padding: EdgeInsets, child: RenderBox? = nil) {
        self.padding = padding
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let insets = padding
        guard let child else {
            return constraints.constrain(Size(width: insets.horizontal, height: insets.vertical))
        }
        child.layout(constraints.deflate(insets), parentUsesSize: true)
        setBoxOffset(Offset(dx: insets.left, dy: insets.top), for: child)
        return constraints.constrain(
            Size(width: child.size.width + insets.horizontal, height: child.size.height + insets.vertical)
        )
    }
}

/// Applies `additionalConstraints` to its child, clamped into the constraints it receives.
/// Use `additionalConstraints: .tightFor(width:height:)` for a SizedBox.
public final class RenderConstrainedBox: RenderProxyBox {
    /// Constraints added on top of the parent's, clamped into them.
    public var additionalConstraints: BoxConstraints {
        didSet {
            if oldValue != additionalConstraints {
                markNeedsLayout()
            }
        }
    }

    /// Creates a constrained box with an optional child.
    public init(additionalConstraints: BoxConstraints = BoxConstraints(), child: RenderBox? = nil) {
        self.additionalConstraints = additionalConstraints
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let effective = additionalConstraints.enforce(constraints)
        guard let child else {
            return effective.smallest
        }
        child.layout(effective, parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        return child.size
    }
}
