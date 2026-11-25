import AdigaFoundation
import AdigaGraphics

/// A sliver that stacks box children top to bottom (Flutter's RenderSliverList, vertical subset).
///
/// Each child is laid out at the full cross-axis width of the viewport and with its own height. The children are
/// stacked in order, and each child's offset is stored in its `BoxParentData`. Only the children that overlap the
/// visible range are painted or hit-tested.
///
/// Children are created eagerly by the caller. Lazy creation comes with `SliverChildDelegate` (E14-S3-T1).
///
/// Not yet: lazy children, keep-alive, and horizontal lists.
public final class RenderSliverList: RenderSliver {
    /// The children in order. Set them with `setChildren(_:)`.
    public private(set) var children: [RenderBox] = []

    /// Creates an empty list.
    public override init() {
        super.init()
    }

    /// Replaces the children. Drops the ones no longer present and adopts the new ones.
    public func setChildren(_ newChildren: [RenderBox]) {
        let newIDs = Set(newChildren.map { ObjectIdentifier($0) })
        let oldIDs = Set(children.map { ObjectIdentifier($0) })
        for old in children where !newIDs.contains(ObjectIdentifier(old)) {
            dropChild(old)
        }
        for child in newChildren where !oldIDs.contains(ObjectIdentifier(child)) {
            adoptChild(child)
        }
        children = newChildren
        markNeedsLayout()
    }

    public override func setupParentData(_ child: RenderObject) {
        if !(child.parentData is BoxParentData) {
            child.parentData = BoxParentData()
        }
    }

    public override func visitChildren(_ visitor: (RenderObject) -> Void) {
        for child in children {
            visitor(child)
        }
    }

    /// Inserts `child` into `children` at `index` (clamped), adopting it. Moves it when it is already a child.
    public override func insertChild(_ child: RenderObject, at index: Int) {
        guard let box = child as? RenderBox else {
            preconditionFailure("RenderSliverList accepts only RenderBox children, got \(type(of: child))")
        }
        if children.contains(where: { $0 === box }) {
            moveChild(box, to: index)
            return
        }
        if let previous = box.parent, previous !== self {
            previous.removeChild(box)
        }
        children.insert(box, at: Swift.min(Swift.max(index, 0), children.count))
        adoptChild(box)
        markNeedsLayout()
    }

    /// Removes `child` from `children` and drops it.
    public override func removeChild(_ child: RenderObject) {
        guard let index = children.firstIndex(where: { $0 === child }) else { return }
        children.remove(at: index)
        dropChild(child)
        markNeedsLayout()
    }

    /// Moves an existing child to `index` in `children` (clamped).
    public override func moveChild(_ child: RenderObject, to index: Int) {
        guard let current = children.firstIndex(where: { $0 === child }) else { return }
        let box = children.remove(at: current)
        children.insert(box, at: Swift.min(Swift.max(index, 0), children.count))
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Lays out each child at the cross-axis width and stacks them. The scroll extent is the sum of the child
    /// heights; the paint extent is the part of it that lies in the remaining viewport space after the scroll offset.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let width = constraints.crossAxisExtent
        var position = 0.0
        for child in children {
            child.layout(
                BoxConstraints(minWidth: width, maxWidth: width, minHeight: 0, maxHeight: .infinity),
                parentUsesSize: true)
            (child.parentData as? BoxParentData)?.offset = Offset(dx: 0, dy: position)
            position += child.size.height
        }
        let paintExtent = Swift.min(Swift.max(position - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: position, paintExtent: paintExtent, maxPaintExtent: position)
    }

    /// Paints the children that overlap the visible range, at their stacked positions.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let visibleStart = sliverConstraints?.scrollOffset ?? 0
        let visibleEnd = visibleStart + (sliverConstraints?.remainingPaintExtent ?? 0)
        for child in children {
            let top = mainOffset(of: child)
            guard top + child.size.height > visibleStart, top < visibleEnd else { continue }
            child.paintNode(into: &canvas, offset: offset + Offset(dx: 0, dy: top))
        }
    }

    /// Hit tests the children in reverse paint order, in each child's coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in children.reversed() {
            let local = position - Offset(dx: 0, dy: mainOffset(of: child))
            if child.hitTest(&result, position: local) {
                return true
            }
        }
        return false
    }

    /// The top edge of `child` in the sliver's coordinates, as stored by the last layout.
    private func mainOffset(of child: RenderBox) -> Double {
        (child.parentData as? BoxParentData)?.offset.dy ?? 0
    }
}
