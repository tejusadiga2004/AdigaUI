import AdigaFoundation
import AdigaGraphics

/// A sliver that adds space around one sliver child (Flutter's RenderSliverPadding, vertical subset).
///
/// The top inset goes before the child along the main axis, and the bottom inset after it. The left and right insets
/// narrow the child's cross-axis width and move it right. The insets scroll with the content, so the sliver's scroll
/// extent is the top inset plus the child's scroll extent plus the bottom inset.
///
/// Not yet: horizontal lists, and insets that change with the scroll direction.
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

    /// Lays the child out inside the padding. The visible part of the top inset is taken out of the paint space
    /// before the child is laid out.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let before = padding.top
        let after = padding.bottom
        let visibleBefore = Swift.min(Swift.max(before - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        let childGeometry: SliverGeometry
        if let child {
            childGeometry = child.layoutSliver(
                SliverConstraints(
                    scrollOffset: Swift.max(0, constraints.scrollOffset - before),
                    remainingPaintExtent: constraints.remainingPaintExtent - visibleBefore,
                    viewportMainAxisExtent: constraints.viewportMainAxisExtent,
                    crossAxisExtent: Swift.max(0, constraints.crossAxisExtent - padding.left - padding.right),
                    remainingCacheExtent: 0))
        } else {
            childGeometry = .zero
        }
        let total = before + childGeometry.scrollExtent + after
        let paintExtent = Swift.min(Swift.max(total - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: total, paintExtent: paintExtent, maxPaintExtent: total)
    }

    /// Paints the child at its inset position.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        child?.paintNode(into: &canvas, offset: offset + Offset(dx: padding.left, dy: padding.top))
    }

    /// Hit tests the child in its inset coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        child?.hitTest(&result, position: position - Offset(dx: padding.left, dy: padding.top)) ?? false
    }
}
