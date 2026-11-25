import AdigaFoundation

/// What a sliver is given by its viewport each layout: how far it is scrolled, how much of the viewport is left, and
/// the cross-axis size (Flutter's `SliverConstraints`, vertical subset).
///
/// v1 supports a top-to-bottom main axis only. Growth is always forward, so Flutter's axis direction, growth
/// direction and reverse-scroll fields are omitted.
public struct SliverConstraints: Hashable, Sendable {
    /// How far the sliver's content has scrolled past the top of the viewport, in logical points. Zero while the
    /// leading edge is still visible.
    public var scrollOffset: Double
    /// Extent of the sliver before this one that overlaps it, in logical points (pinned headers, for example).
    public var overlap: Double
    /// Main-axis extent of the viewport that is still unused by earlier slivers, in logical points.
    public var remainingPaintExtent: Double
    /// Main-axis extent of the viewport, in logical points.
    public var viewportMainAxisExtent: Double
    /// Cross-axis extent (the width, for a vertical list), in logical points.
    public var crossAxisExtent: Double
    /// Scroll offset at which the cache area starts, relative to `scrollOffset`, in logical points.
    public var cacheOrigin: Double
    /// Main-axis extent still available for the cache area, in logical points.
    public var remainingCacheExtent: Double

    /// Creates sliver constraints. Negative extents are not valid; `SliverGeometry.isConsistent` checks the output
    /// side, and the viewport is responsible for the input side.
    public init(
        scrollOffset: Double,
        overlap: Double = 0,
        remainingPaintExtent: Double,
        viewportMainAxisExtent: Double,
        crossAxisExtent: Double,
        cacheOrigin: Double = 0,
        remainingCacheExtent: Double
    ) {
        self.scrollOffset = scrollOffset
        self.overlap = overlap
        self.remainingPaintExtent = remainingPaintExtent
        self.viewportMainAxisExtent = viewportMainAxisExtent
        self.crossAxisExtent = crossAxisExtent
        self.cacheOrigin = cacheOrigin
        self.remainingCacheExtent = remainingCacheExtent
    }
}

/// What a sliver reports back to its viewport after layout (Flutter's `SliverGeometry`, vertical subset).
public struct SliverGeometry: Hashable, Sendable {
    /// How far the scroll view can scroll because of this sliver, in logical points.
    public var scrollExtent: Double
    /// How much of the viewport this sliver paints, in logical points.
    public var paintExtent: Double
    /// The most this sliver could paint if the viewport were large enough, in logical points.
    public var maxPaintExtent: Double
    /// How much of the layout space this sliver takes up, in logical points.
    public var layoutExtent: Double
    /// How much of the cache area this sliver used, in logical points.
    public var cacheExtent: Double
    /// Whether the sliver paints outside its own extent, so the viewport must not clip it away.
    public var hasVisualOverflow: Bool

    /// Creates sliver geometry. `layoutExtent` defaults to `paintExtent`, which is the common case.
    public init(
        scrollExtent: Double = 0,
        paintExtent: Double = 0,
        maxPaintExtent: Double = 0,
        layoutExtent: Double? = nil,
        cacheExtent: Double = 0,
        hasVisualOverflow: Bool = false
    ) {
        self.scrollExtent = scrollExtent
        self.paintExtent = paintExtent
        self.maxPaintExtent = maxPaintExtent
        self.layoutExtent = layoutExtent ?? paintExtent
        self.cacheExtent = cacheExtent
        self.hasVisualOverflow = hasVisualOverflow
    }

    /// A sliver with no extent. A sliver that is scrolled past its end, or is not visible, reports this.
    public static let zero = SliverGeometry()

    /// True when every extent is finite and non-negative, and the paint extent does not exceed the maximum.
    public var isConsistent: Bool {
        let extents = [scrollExtent, paintExtent, maxPaintExtent, layoutExtent, cacheExtent]
        return extents.allSatisfy { $0.isFinite && $0 >= 0 } && paintExtent <= maxPaintExtent
    }
}
