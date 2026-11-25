import AdigaFoundation
import AdigaGraphics

/// A sliver that lays box children out in a grid of equal cells (Flutter's RenderSliverGrid, fixed-count subset).
///
/// The cross axis is split into `crossAxisCount` equal columns. Each row is `mainAxisExtent` tall. Children fill
/// their cells, in order, row by row. The scroll extent is the number of rows times the row height. Only the cells
/// that overlap the visible range are painted or hit-tested.
///
/// Not yet: spacing between cells, aspect-ratio cells, and per-child main-axis extents.
public final class RenderSliverGrid: RenderSliver {
    /// The children in order. Set them with `setChildren(_:)`.
    public private(set) var children: [RenderBox] = []

    /// Number of columns. Must be at least one.
    public var crossAxisCount: Int {
        didSet {
            precondition(crossAxisCount >= 1, "RenderSliverGrid needs at least one column")
            if oldValue != crossAxisCount {
                markNeedsLayout()
            }
        }
    }

    /// Height of each row, in logical points.
    public var mainAxisExtent: Double {
        didSet {
            if oldValue != mainAxisExtent {
                markNeedsLayout()
            }
        }
    }

    /// Creates an empty grid with `crossAxisCount` columns and rows `mainAxisExtent` tall.
    public init(crossAxisCount: Int, mainAxisExtent: Double) {
        precondition(crossAxisCount >= 1, "RenderSliverGrid needs at least one column")
        self.crossAxisCount = crossAxisCount
        self.mainAxisExtent = mainAxisExtent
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
            preconditionFailure("RenderSliverGrid accepts only RenderBox children, got \(type(of: child))")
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

    /// Lays each child out in its cell and places it. The scroll extent is the row count times the row height.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let cellWidth = constraints.crossAxisExtent / Double(crossAxisCount)
        for (index, child) in children.enumerated() {
            child.layout(
                BoxConstraints.tight(Size(width: cellWidth, height: mainAxisExtent)),
                parentUsesSize: true)
            let row = index / crossAxisCount
            let column = index % crossAxisCount
            (child.parentData as? BoxParentData)?.offset = Offset(
                dx: Double(column) * cellWidth, dy: Double(row) * mainAxisExtent)
        }
        let rows = (children.count + crossAxisCount - 1) / crossAxisCount
        let total = Double(rows) * mainAxisExtent
        let paintExtent = Swift.min(Swift.max(total - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: total, paintExtent: paintExtent, maxPaintExtent: total)
    }

    /// Paints the cells that overlap the visible range.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let visibleStart = sliverConstraints?.scrollOffset ?? 0
        let visibleEnd = visibleStart + (sliverConstraints?.remainingPaintExtent ?? 0)
        for child in children {
            let origin = cellOrigin(of: child)
            guard origin.dy + mainAxisExtent > visibleStart, origin.dy < visibleEnd else { continue }
            child.paintNode(into: &canvas, offset: offset + origin)
        }
    }

    /// Hit tests the children in reverse paint order, in each child's coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for child in children.reversed() {
            if child.hitTest(&result, position: position - cellOrigin(of: child)) {
                return true
            }
        }
        return false
    }

    /// The top-left corner of `child`'s cell in the sliver's coordinates, as stored by the last layout.
    private func cellOrigin(of child: RenderBox) -> Offset {
        (child.parentData as? BoxParentData)?.offset ?? .zero
    }
}
