import AdigaFoundation
import AdigaGraphics

/// A sliver that lays box children out in a grid of equal cells (Flutter's RenderSliverGrid, fixed-count subset).
///
/// The cross axis is split into `crossAxisCount` equal columns. Each row is `mainAxisExtent` tall. Children fill
/// their cells, in order, row by row. The scroll extent is the number of rows times the row height. Only the cells
/// that overlap the visible range are painted or hit-tested.
///
/// Spacing (`crossAxisSpacing` between columns, `mainAxisSpacing` between rows) is applied between cells, not at the
/// edges. A cell is `mainAxisExtent` tall, unless `childAspectRatio` (width over height) gives it a height from its
/// width, or `childHeights` gives each child its own height. A row is as tall as its tallest cell.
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

    /// Space between columns, in logical points.
    public var crossAxisSpacing: Double {
        didSet {
            if oldValue != crossAxisSpacing {
                markNeedsLayout()
            }
        }
    }

    /// Space between rows, in logical points.
    public var mainAxisSpacing: Double {
        didSet {
            if oldValue != mainAxisSpacing {
                markNeedsLayout()
            }
        }
    }

    /// Width over height of each cell, or nil to use `mainAxisExtent`. Positive when set. Takes priority over
    /// `childHeights`.
    public var childAspectRatio: Double? {
        didSet {
            if oldValue != childAspectRatio {
                markNeedsLayout()
            }
        }
    }

    /// The height of each child, by index, or nil to use `mainAxisExtent`. A child past the end uses `mainAxisExtent`.
    public var childHeights: [Double]? {
        didSet {
            if oldValue != childHeights {
                markNeedsLayout()
            }
        }
    }

    /// Creates an empty grid with `crossAxisCount` columns and rows `mainAxisExtent` tall.
    public init(
        crossAxisCount: Int,
        mainAxisExtent: Double,
        crossAxisSpacing: Double = 0,
        mainAxisSpacing: Double = 0,
        childAspectRatio: Double? = nil,
        childHeights: [Double]? = nil
    ) {
        precondition(crossAxisCount >= 1, "RenderSliverGrid needs at least one column")
        precondition(childAspectRatio == nil || childAspectRatio! > 0, "childAspectRatio must be positive")
        self.crossAxisCount = crossAxisCount
        self.mainAxisExtent = mainAxisExtent
        self.crossAxisSpacing = crossAxisSpacing
        self.mainAxisSpacing = mainAxisSpacing
        self.childAspectRatio = childAspectRatio
        self.childHeights = childHeights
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

    /// Lays each child out in its cell, sizes each row to its tallest cell, and places the rows and columns with the
    /// spacing. The scroll extent is the total of the row heights and the spacing between them.
    public override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let columns = Double(crossAxisCount)
        let cellWidth = Swift.max(0, (constraints.crossAxisExtent - crossAxisSpacing * (columns - 1)) / columns)
        var rowHeights: [Double] = []
        for (index, child) in children.enumerated() {
            let height = cellHeight(index: index, cellWidth: cellWidth)
            child.layout(BoxConstraints.tight(Size(width: cellWidth, height: height)), parentUsesSize: true)
            let row = index / crossAxisCount
            if row >= rowHeights.count {
                rowHeights.append(0)
            }
            rowHeights[row] = Swift.max(rowHeights[row], child.size.height)
        }

        var rowTops: [Double] = []
        var top = 0.0
        for height in rowHeights {
            rowTops.append(top)
            top += height + mainAxisSpacing
        }
        let total = rowHeights.isEmpty ? 0 : top - mainAxisSpacing
        for (index, child) in children.enumerated() {
            let row = index / crossAxisCount
            let column = index % crossAxisCount
            (child.parentData as? BoxParentData)?.offset = Offset(
                dx: Double(column) * (cellWidth + crossAxisSpacing), dy: rowTops[row])
        }
        let paintExtent = Swift.min(Swift.max(total - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: total, paintExtent: paintExtent, maxPaintExtent: total)
    }

    /// The height a child's cell should be: from the aspect ratio, else its own height, else `mainAxisExtent`.
    private func cellHeight(index: Int, cellWidth: Double) -> Double {
        if let childAspectRatio {
            return cellWidth / childAspectRatio
        }
        if let childHeights, index < childHeights.count {
            return childHeights[index]
        }
        return mainAxisExtent
    }

    /// Paints the cells that overlap the visible range.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        let visibleStart = sliverConstraints?.scrollOffset ?? 0
        let visibleEnd = visibleStart + (sliverConstraints?.remainingPaintExtent ?? 0)
        for child in children {
            let origin = cellOrigin(of: child)
            guard origin.dy + child.size.height > visibleStart, origin.dy < visibleEnd else { continue }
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
