import AdigaFoundation
import AdigaGraphics

/// A sliver that adds space around one sliver child (Flutter's RenderSliverPadding, vertical subset).
///
/// The top inset goes before the child along the main axis, and the bottom inset after it. The left and right insets
/// narrow the child's cross-axis width and move it right. The insets scroll with the content, so the sliver's scroll
/// extent is the top inset plus the child's scroll extent plus the bottom inset.
///
/// The insets follow the axis: vertically the top and bottom are along it, horizontally the left and right are.
public final class RenderSliverPadding: RenderSliver {
    /// The space around the child, in logical points.
    public var padding: EdgeInsets {
        didSet {
            if oldValue != padding {
                markNeedsLayout()
            }
        }
    }

    /// The sliver child, or `nil` for an empty padding.
    public private(set) var child: RenderSliver?

    /// Creates a padding sliver with no child.
    public init(padding: EdgeInsets) {
        self.padding = padding
        super.init()
    }

    /// Sets the child, dropping the previous one. Pass `nil` to remove it.
    public func setChild(_ newChild: RenderSliver?) {
        if let old = child, old !== newChild {
            dropChild(old)
        }
        child = newChild
        if let newChild {
            adoptChild(newChild)
        }
        markNeedsLayout()
    }

    public override func visitChildren(_ visitor: (RenderObject) -> Void) {
        if let child {
            visitor(child)
        }
    }

    /// Replaces the child when `object` is a sliver, adopting it. Other kinds of children are rejected.
    public override func insertChild(_ object: RenderObject, at index: Int) {
        guard let sliver = object as? RenderSliver else {
            preconditionFailure("RenderSliverPadding accepts only RenderSliver children, got \(type(of: object))")
        }
        setChild(sliver)
    }

    /// Removes the child when `object` is it.
    public override func removeChild(_ object: RenderObject) {
        guard child === object else { return }
        child = nil
        dropChild(object)
        markNeedsLayout()
    }

    /// Lays the child out inside the padding. Along the scroll axis the leading inset is taken out of the paint space
    /// before the child is laid out, and across it both insets narrow the child.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let horizontal = constraints.axis == .horizontal
        let before = horizontal ? padding.left : padding.top
        let after = horizontal ? padding.right : padding.bottom
        let crossInsets = horizontal ? padding.top + padding.bottom : padding.left + padding.right
        let visibleBefore = Swift.min(Swift.max(before - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        let childGeometry: SliverGeometry
        if let child {
            childGeometry = child.layoutSliver(
                SliverConstraints(
                    scrollOffset: Swift.max(0, constraints.scrollOffset - before),
                    remainingPaintExtent: constraints.remainingPaintExtent - visibleBefore,
                    viewportMainAxisExtent: constraints.viewportMainAxisExtent,
                    crossAxisExtent: Swift.max(0, constraints.crossAxisExtent - crossInsets),
                    cacheOrigin: constraints.cacheOrigin,
                    remainingCacheExtent: constraints.remainingCacheExtent,
                    axis: constraints.axis))
        } else {
            childGeometry = .zero
        }
        let total = before + childGeometry.scrollExtent + after
        let paintExtent = Swift.min(Swift.max(total - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: total, paintExtent: paintExtent, maxPaintExtent: total)
    }

    /// Where the child's origin sits in the padding's coordinates. The left and top insets are the same whichever way
    /// the axis runs: the leading inset is along the axis, and the other one is across it.
    private var childOrigin: Offset {
        Offset(dx: padding.left, dy: padding.top)
    }

    /// Paints the child at its inset position.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        child?.paintNode(into: &canvas, offset: offset + childOrigin)
    }

    /// Hit tests the child in its inset coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        child?.hitTest(&result, position: position - childOrigin) ?? false
    }
}
