import AdigaFoundation

/// Limits the constraints its child gets, but only in a dimension the parent leaves unbounded (Flutter's LimitedBox).
/// A bounded parent constraint passes through unchanged. Without a child it takes the smallest size it may. Used by
/// `Container` so that a child-less box can expand without becoming infinite.
public final class RenderLimitedBox: RenderProxyBox {
    /// The width limit applied when the parent's width is unbounded.
    public var maxWidth: Double {
        didSet {
            if oldValue != maxWidth {
                markNeedsLayout()
            }
        }
    }

    /// The height limit applied when the parent's height is unbounded.
    public var maxHeight: Double {
        didSet {
            if oldValue != maxHeight {
                markNeedsLayout()
            }
        }
    }

    /// Creates a limited box with an optional child.
    public init(maxWidth: Double = .infinity, maxHeight: Double = .infinity, child: RenderBox? = nil) {
        self.maxWidth = maxWidth
        self.maxHeight = maxHeight
        super.init()
        self.child = child
    }

    public override func performLayout(constraints: BoxConstraints) -> Size {
        let limited = BoxConstraints(
            minWidth: constraints.minWidth,
            maxWidth: constraints.hasBoundedWidth ? constraints.maxWidth : Swift.max(constraints.minWidth, maxWidth),
            minHeight: constraints.minHeight,
            maxHeight: constraints.hasBoundedHeight ? constraints.maxHeight : Swift.max(constraints.minHeight, maxHeight)
        )
        guard let child else {
            return limited.smallest
        }
        child.layout(limited, parentUsesSize: true)
        setBoxOffset(.zero, for: child)
        return child.size
    }
}
