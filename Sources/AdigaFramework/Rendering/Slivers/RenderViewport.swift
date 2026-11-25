import AdigaFoundation
import AdigaGraphics

/// A box that shows slivers along the vertical axis, scrolled by `scrollOffset` (Flutter's RenderViewport, vertical
/// subset).
///
/// It lays out the slivers in order. Each one gets the scroll offset and the viewport space that the earlier slivers
/// left. Its leading edge is placed with `SliverParentData.paintOffset`, and painting is clipped to the viewport. The
/// viewport takes the largest size its constraints allow.
///
/// It does not clamp `scrollOffset`. `ScrollPhysics` clamps it (E14-S2-T2), using `maxScrollExtent`.
///
/// Not yet: horizontal and reversed axes, cache extents, and scroll anchors.
public final class RenderViewport: RenderBox {
    /// The slivers in paint order. Set them with `setSlivers(_:)`.
    public private(set) var slivers: [RenderSliver] = []

    /// How far the content has scrolled past the top of the viewport, in logical points.
    public var scrollOffset: Double {
        didSet {
            if oldValue != scrollOffset {
                markNeedsLayout()
            }
        }
    }

    /// How far the content can scroll: the total scroll extent minus the viewport height, never below zero. Set by
    /// layout.
    public private(set) var maxScrollExtent: Double = 0

    /// Creates a viewport at `scrollOffset` with no slivers.
    public init(scrollOffset: Double = 0) {
        self.scrollOffset = scrollOffset
        super.init()
    }

    /// Replaces the slivers. Drops the ones no longer present and adopts the new ones.
    public func setSlivers(_ newSlivers: [RenderSliver]) {
        let newIDs = Set(newSlivers.map { ObjectIdentifier($0) })
        let oldIDs = Set(slivers.map { ObjectIdentifier($0) })
        for old in slivers where !newIDs.contains(ObjectIdentifier(old)) {
            dropChild(old)
        }
        for sliver in newSlivers where !oldIDs.contains(ObjectIdentifier(sliver)) {
            adoptChild(sliver)
        }
        slivers = newSlivers
        markNeedsLayout()
    }

    public override func setupParentData(_ child: RenderObject) {
        if !(child.parentData is SliverParentData) {
            child.parentData = SliverParentData()
        }
    }

    public override func visitChildren(_ visitor: (RenderObject) -> Void) {
        for sliver in slivers {
            visitor(sliver)
        }
    }

    /// Inserts `child` into `slivers` at `index` (clamped), adopting it. Moves it when it is already a child.
    public override func insertChild(_ child: RenderObject, at index: Int) {
        guard let sliver = child as? RenderSliver else {
            preconditionFailure("RenderViewport accepts only RenderSliver children, got \(type(of: child))")
        }
        if slivers.contains(where: { $0 === sliver }) {
            moveChild(sliver, to: index)
            return
        }
        if let previous = sliver.parent, previous !== self {
            previous.removeChild(sliver)
        }
        slivers.insert(sliver, at: Swift.min(Swift.max(index, 0), slivers.count))
        adoptChild(sliver)
        markNeedsLayout()
    }

    /// Removes `child` from `slivers` and drops it.
    public override func removeChild(_ child: RenderObject) {
        guard let index = slivers.firstIndex(where: { $0 === child }) else { return }
        slivers.remove(at: index)
        dropChild(child)
        markNeedsLayout()
    }

    /// Moves an existing sliver to `index` in `slivers` (clamped).
    public override func moveChild(_ child: RenderObject, to index: Int) {
        guard let current = slivers.firstIndex(where: { $0 === child }) else { return }
        let sliver = slivers.remove(at: current)
        slivers.insert(sliver, at: Swift.min(Swift.max(index, 0), slivers.count))
        markNeedsLayout()
        markNeedsPaint()
    }

    /// Lays out each sliver in order and records where it starts. The viewport size is the largest the constraints
    /// allow; an unbounded axis falls back to its minimum.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        let width = constraints.maxWidth.isFinite ? constraints.maxWidth : constraints.minWidth
        let height = constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight
        var precedingScrollExtent = 0.0
        var precedingPaintExtent = 0.0
        for sliver in slivers {
            let geometry = sliver.layoutSliver(
                SliverConstraints(
                    scrollOffset: Swift.max(0, scrollOffset - precedingScrollExtent),
                    remainingPaintExtent: Swift.max(0, height - precedingPaintExtent),
                    viewportMainAxisExtent: height,
                    crossAxisExtent: width,
                    remainingCacheExtent: 0))
            sliverData(sliver).paintOffset = precedingScrollExtent - scrollOffset
            precedingPaintExtent += geometry.paintExtent
            precedingScrollExtent += geometry.scrollExtent
        }
        maxScrollExtent = Swift.max(0, precedingScrollExtent - height)
        return Size(width: width, height: height)
    }

    /// Paints each sliver at its leading edge, clipped to the viewport.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.clipRect(Rect.fromOriginSize(offset, size))
        for sliver in slivers {
            sliver.paintNode(into: &canvas, offset: offset + Offset(dx: 0, dy: sliverData(sliver).paintOffset))
        }
        canvas.restore()
    }

    /// Hits the slivers in reverse paint order, in each sliver's coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        for sliver in slivers.reversed() {
            let local = position - Offset(dx: 0, dy: sliverData(sliver).paintOffset)
            if sliver.hitTest(&result, position: local) {
                return true
            }
        }
        return false
    }

    private func sliverData(_ sliver: RenderSliver) -> SliverParentData {
        guard let data = sliver.parentData as? SliverParentData else {
            preconditionFailure("A sliver child of RenderViewport must have SliverParentData")
        }
        return data
    }
}
