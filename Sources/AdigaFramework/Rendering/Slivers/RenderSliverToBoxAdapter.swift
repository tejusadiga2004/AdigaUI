import AdigaFoundation
import AdigaGraphics

/// A sliver that holds one box child, so an ordinary widget can sit in a list of slivers (Flutter's
/// RenderSliverToBoxAdapter).
///
/// The child gets the cross-axis width of the viewport and its own height. The sliver's scroll extent is that height,
/// and the child is painted at the sliver's leading edge.
///
/// Not yet: a child that reports its size only after its parent asks for it (intrinsic sizes), and horizontal lists.
public final class RenderSliverToBoxAdapter: RenderSliver {
    /// The box child, or `nil` for an empty sliver.
    public private(set) var child: RenderBox?

    /// Creates an adapter with no child.
    public override init() {
        super.init()
    }

    /// Sets the child, dropping the previous one. Pass `nil` to remove it.
    public func setChild(_ newChild: RenderBox?) {
        if let old = child, old !== newChild {
            dropChild(old)
        }
        child = newChild
        if let newChild {
            adoptChild(newChild)
        }
        markNeedsLayout()
    }

    public override func setupParentData(_ object: RenderObject) {
        if !(object.parentData is BoxParentData) {
            object.parentData = BoxParentData()
        }
    }

    public override func visitChildren(_ visitor: (RenderObject) -> Void) {
        if let child {
            visitor(child)
        }
    }

    /// Replaces the child when `object` is a box, adopting it. Other kinds of children are rejected.
    public override func insertChild(_ object: RenderObject, at index: Int) {
        guard let box = object as? RenderBox else {
            preconditionFailure("RenderSliverToBoxAdapter accepts only RenderBox children, got \(type(of: object))")
        }
        setChild(box)
    }

    /// Removes the child when `object` is it.
    public override func removeChild(_ object: RenderObject) {
        guard child === object else { return }
        child = nil
        dropChild(object)
        markNeedsLayout()
    }

    /// Lays the child out at the cross-axis width and reports its height as the scroll extent.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        guard let child else {
            return .zero
        }
        let width = constraints.crossAxisExtent
        child.layout(
            BoxConstraints(minWidth: width, maxWidth: width, minHeight: 0, maxHeight: .infinity),
            parentUsesSize: true)
        let extent = child.size.height
        let paintExtent = Swift.min(Swift.max(extent - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: extent, paintExtent: paintExtent, maxPaintExtent: extent)
    }

    /// Paints the child at the sliver's leading edge.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        child?.paintNode(into: &canvas, offset: offset)
    }

    /// Hit tests the child in its own coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        child?.hitTest(&result, position: position) ?? false
    }
}
