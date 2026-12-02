import AdigaFoundation
import AdigaGraphics

/// A box that shows slivers along one axis, scrolled by `scrollOffset` (Flutter's RenderViewport). The axis is vertical
/// by default; horizontal shows the slivers from left to right.
///
/// It lays out the slivers in order. Each one gets the scroll offset and the viewport space that the earlier slivers
/// left, and the cache extent beyond the viewport. Its leading edge is placed with `SliverParentData.paintOffset`, and
/// painting is clipped to the viewport. With `reverse`, the content starts at the far end and grows back toward it.
///
/// A sliver can ask for a scroll offset correction (`SliverGeometry.scrollOffsetCorrection`), for example to keep an
/// anchored row in place when rows are inserted above it. The viewport applies it, lays out again, and reports the new
/// offset through `onScrollOffsetCorrected`.
///
/// It does not clamp `scrollOffset`. `ScrollPhysics` clamps it (E14-S2-T2), using `maxScrollExtent`.
public final class RenderViewport: RenderBox {
    /// The slivers in paint order. Set them with `setSlivers(_:)`.
    public private(set) var slivers: [RenderSliver] = []

    /// How far the content has scrolled past the leading edge of the viewport, in logical points.
    public var scrollOffset: Double {
        didSet {
            if oldValue != scrollOffset {
                markNeedsLayout()
            }
        }
    }

    /// The axis the slivers scroll along.
    public var axis: Axis {
        didSet {
            if oldValue != axis {
                markNeedsLayout()
                markNeedsPaint()
            }
        }
    }

    /// Whether the content starts at the far end of the viewport and grows back toward it.
    public var reverse: Bool {
        didSet {
            if oldValue != reverse {
                markNeedsPaint()
            }
        }
    }

    /// How far beyond each edge of the viewport slivers are laid out and kept, in logical points.
    public var cacheExtent: Double {
        didSet {
            if oldValue != cacheExtent {
                markNeedsLayout()
            }
        }
    }

    /// Called with the new scroll offset after a sliver corrects it during layout. `ScrollController` sets it, so its
    /// position follows the viewport.
    public var onScrollOffsetCorrected: (@MainActor (Double) -> Void)?

    /// How far the content can scroll: the total scroll extent minus the viewport extent, never below zero. Set by
    /// layout.
    public private(set) var maxScrollExtent: Double = 0

    /// Creates a viewport at `scrollOffset` with no slivers.
    public init(
        scrollOffset: Double = 0, axis: Axis = .vertical, reverse: Bool = false, cacheExtent: Double = 0
    ) {
        self.scrollOffset = scrollOffset
        self.axis = axis
        self.reverse = reverse
        self.cacheExtent = cacheExtent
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

    /// Lays out the slivers and applies any scroll offset correction they ask for. The viewport size is the largest the
    /// constraints allow; an unbounded axis falls back to its minimum.
    public override func performLayout(constraints: BoxConstraints) -> Size {
        let width = constraints.maxWidth.isFinite ? constraints.maxWidth : constraints.minWidth
        let height = constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight
        for _ in 0..<3 {
            let correction = layoutSlivers(width: width, height: height)
            guard correction != 0 else { break }
            scrollOffset += correction
            let corrected = scrollOffset
            let report = onScrollOffsetCorrected
            MainActor.assumeIsolated { report?(corrected) }
        }
        // Lay out once more at the final offset, so the slivers and the scroll range agree with it.
        _ = layoutSlivers(width: width, height: height)
        return Size(width: width, height: height)
    }

    /// Lays each sliver out in order and records where it starts. Returns the correction that the slivers asked for
    /// (zero when none), so the caller can apply it and lay out again.
    private func layoutSlivers(width: Double, height: Double) -> Double {
        let horizontal = axis == .horizontal
        let mainExtent = horizontal ? width : height
        let crossExtent = horizontal ? height : width
        var precedingScrollExtent = 0.0
        var precedingPaintExtent = 0.0
        var correction = 0.0
        for sliver in slivers {
            let geometry = sliver.layoutSliver(
                SliverConstraints(
                    scrollOffset: Swift.max(0, scrollOffset - precedingScrollExtent),
                    remainingPaintExtent: Swift.max(0, mainExtent - precedingPaintExtent),
                    viewportMainAxisExtent: mainExtent,
                    crossAxisExtent: crossExtent,
                    cacheOrigin: -cacheExtent,
                    remainingCacheExtent: cacheExtent * 2 + mainExtent,
                    axis: axis))
            sliverData(sliver).paintOffset = precedingScrollExtent - scrollOffset
            precedingPaintExtent += geometry.paintExtent
            precedingScrollExtent += geometry.scrollExtent
            if correction == 0 {
                correction = geometry.scrollOffsetCorrection
            }
        }
        maxScrollExtent = Swift.max(0, precedingScrollExtent - mainExtent)
        return correction
    }

    /// Paints each sliver at its leading edge, clipped to the viewport. A reversed viewport paints the content mirrored
    /// along its axis, so the start of the content is at the far end.
    public override func paint(into canvas: inout Canvas, offset: Offset) {
        canvas.save()
        canvas.clipRect(Rect.fromOriginSize(offset, size))
        canvas.translate(offset)
        if reverse {
            canvas.transform(mirror())
        }
        for sliver in slivers {
            sliver.paintNode(into: &canvas, offset: alongAxis(sliverData(sliver).paintOffset))
        }
        canvas.restore()
    }

    /// Hits the slivers in reverse paint order, in each sliver's coordinates.
    public override func hitTestChildren(_ result: inout HitTestResult, position: Offset) -> Bool {
        let local = reverse ? mirrored(position) : position
        for sliver in slivers.reversed() {
            let inSliver = local - alongAxis(sliverData(sliver).paintOffset)
            if sliver.hitTest(&result, position: inSliver) {
                return true
            }
        }
        return false
    }

    /// The matrix that mirrors the viewport along its axis, about the far edge: y becomes height minus y, or x becomes
    /// width minus x.
    private func mirror() -> Matrix4 {
        if axis == .horizontal {
            return Matrix4.translation(size.width, 0) * Matrix4.scale(-1, 1)
        }
        return Matrix4.translation(0, size.height) * Matrix4.scale(1, -1)
    }

    /// The position in the mirrored content that a viewport position corresponds to.
    private func mirrored(_ position: Offset) -> Offset {
        if axis == .horizontal {
            return Offset(dx: size.width - position.dx, dy: position.dy)
        }
        return Offset(dx: position.dx, dy: size.height - position.dy)
    }

    /// An offset `distance` along the scroll axis, from the origin.
    private func alongAxis(_ distance: Double) -> Offset {
        axis == .horizontal ? Offset(dx: distance, dy: 0) : Offset(dx: 0, dy: distance)
    }

    private func sliverData(_ sliver: RenderSliver) -> SliverParentData {
        guard let data = sliver.parentData as? SliverParentData else {
            preconditionFailure("A sliver child of RenderViewport must have SliverParentData")
        }
        return data
    }
}
