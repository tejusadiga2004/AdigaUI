import AdigaFoundation
import AdigaGraphics

/// A sliver that stacks box children along the scroll axis (Flutter's RenderSliverList).
///
/// Vertically, each child is laid out at the full width of the viewport and with its own height, stacked top to bottom.
/// Horizontally, each child is laid out at the full height and with its own width, stacked left to right. Each child's
/// offset is stored in its `BoxParentData`. Only the children that overlap the visible range are painted or hit-tested.
///
/// Children are created eagerly by the caller. Lazy creation comes with `SliverChildDelegate` (E14-S3-T1).
///
/// Not yet: keep-alive.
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
    /// The child that anchors the scroll position: the first one that was visible at the last layout, and where it was.
    /// When rows are inserted above it, the anchor moves, and the scroll offset is corrected so it stays in place.
    private weak var anchor: RenderBox?
    private var anchorOffset: Double = 0

    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let cross = constraints.crossAxisExtent
        let horizontal = constraints.axis == .horizontal
        // Choose the anchor from the positions of the last layout, before the children move.
        let anchorIsNew = anchor == nil || !children.contains(where: { $0 === anchor })
        let previousAnchorOffset = anchorIsNew ? 0 : anchorOffset

        var position = 0.0
        for child in children {
            if horizontal {
                child.layout(
                    BoxConstraints(minWidth: 0, maxWidth: .infinity, minHeight: cross, maxHeight: cross),
                    parentUsesSize: true)
                (child.parentData as? BoxParentData)?.offset = Offset(dx: position, dy: 0)
                position += child.size.width
            } else {
                child.layout(
                    BoxConstraints(minWidth: cross, maxWidth: cross, minHeight: 0, maxHeight: .infinity),
                    parentUsesSize: true)
                (child.parentData as? BoxParentData)?.offset = Offset(dx: 0, dy: position)
                position += child.size.height
            }
        }

        // An anchored row that moved asks the viewport to scroll by the same amount, so it stays where it was. A newly
        // chosen anchor (the first layout, or its row was removed) has no earlier position to hold, so it asks for no
        // correction. A correction never scrolls before the start of the content.
        var correction = 0.0
        if anchorIsNew {
            anchor = children.first { mainOffset(of: $0) + mainExtent(of: $0) > constraints.scrollOffset }
        } else if let anchor {
            correction = Swift.max(mainOffset(of: anchor) - previousAnchorOffset, -constraints.scrollOffset)
        }
        anchorOffset = anchor.map { mainOffset(of: $0) } ?? 0
        let paintExtent = Swift.min(Swift.max(position - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(
            scrollExtent: position, paintExtent: paintExtent, maxPaintExtent: position,
            scrollOffsetCorrection: correction)
    }

    /// Paints the children that overlap the visible range, extended by the cache on each side, at their stacked
    /// positions.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let cacheBefore = Swift.max(0, -(sliverConstraints?.cacheOrigin ?? 0))
        let visibleStart = (sliverConstraints?.scrollOffset ?? 0) - cacheBefore
        let visibleEnd = (sliverConstraints?.scrollOffset ?? 0) + (sliverConstraints?.remainingPaintExtent ?? 0)
            + cacheBefore
        for child in children {
            let start = mainOffset(of: child)
            guard start + mainExtent(of: child) > visibleStart, start < visibleEnd else { continue }
            child.paintNode(into: &canvas, offset: offset + alongAxis(start))
        }
    }

    /// Hit tests the children in reverse paint order, in each child's coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in children.reversed() {
            let local = position - alongAxis(mainOffset(of: child))
            if child.hitTest(&result, position: local) {
                return true
            }
        }
        return false
    }

    /// Whether the sliver scrolls horizontally, as of the last layout.
    private var horizontal: Bool {
        sliverConstraints?.axis == .horizontal
    }

    /// The leading edge of `child` along the scroll axis, in the sliver's coordinates, as stored by the last layout.
    private func mainOffset(of child: RenderBox) -> Double {
        let offset = (child.parentData as? BoxParentData)?.offset ?? .zero
        return horizontal ? offset.dx : offset.dy
    }

    /// The extent of `child` along the scroll axis.
    private func mainExtent(of child: RenderBox) -> Double {
        horizontal ? child.size.width : child.size.height
    }

    /// An offset `distance` along the scroll axis, from the origin.
    private func alongAxis(_ distance: Double) -> Offset {
        horizontal ? Offset(dx: distance, dy: 0) : Offset(dx: 0, dy: distance)
    }
}
