import AdigaFoundation

/// Positions its child inside itself at `alignment` (Flutter's RenderPositionedBox, i.e. Align).
///
/// The child is laid out under the constraints with the minimums dropped to zero. The box takes the largest size
/// its constraints allow, unless `widthFactor` or `heightFactor` is set or the constraint is unbounded. Then it
/// shrink-wraps the child (times the factor, if any). Painting and hit testing of the child come from `RenderProxyBox`.
///
/// Not yet: intrinsic sizes and baselines.
public final class RenderAlign: RenderProxyBox {
    /// Where the child sits inside this box, with x and y in -1...1.
    public var alignment: Alignment {
        didSet {
            if oldValue != alignment {
                markNeedsLayout()
            }
        }
    }

    /// Width of this box as a multiple of the child's width, or nil to take the parent's width.
    public var widthFactor: Double? {
        didSet {
            if oldValue != widthFactor {
                markNeedsLayout()
            }
        }
    }

    /// Height of this box as a multiple of the child's height, or nil to take the parent's height.
    public var heightFactor: Double? {
        didSet {
            if oldValue != heightFactor {
                markNeedsLayout()
            }
        }
    }

    /// Creates an aligning box with an optional child.
    public init(
        alignment: Alignment = .center,
        widthFactor: Double? = nil,
        heightFactor: Double? = nil,
        child: RenderBox? = nil
    ) {
        self.alignment = alignment
        self.widthFactor = widthFactor
        self.heightFactor = heightFactor
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let shrinkWidth = widthFactor != nil || !constraints.hasBoundedWidth
        let shrinkHeight = heightFactor != nil || !constraints.hasBoundedHeight

        guard let child else {
            return constraints.constrain(
                Size(width: shrinkWidth ? 0 : constraints.maxWidth, height: shrinkHeight ? 0 : constraints.maxHeight)
            )
        }

        child.layout(constraints.loosened, parentUsesSize: true)
        let size = constraints.constrain(
            Size(
                width: shrinkWidth ? child.size.width * (widthFactor ?? 1) : constraints.maxWidth,
                height: shrinkHeight ? child.size.height * (heightFactor ?? 1) : constraints.maxHeight
            )
        )
        let slot = alignment.inscribe(child.size, in: Rect.fromOriginSize(.zero, size))
        setBoxOffset(slot.topLeft, for: child)
        return size
    }
}
