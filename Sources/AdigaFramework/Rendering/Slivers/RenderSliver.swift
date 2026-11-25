import AdigaFoundation

/// Parent data for children of a `RenderViewport`: where the sliver's leading edge sits, along the main axis.
public final class SliverParentData: ParentData {
    /// Position of the sliver's leading edge in the viewport's coordinates, in logical points. Negative when the
    /// sliver starts above the top of the viewport.
    public var paintOffset: Double = 0
}

/// A render object laid out along a scroll axis from `SliverConstraints` (Flutter's RenderSliver).
///
/// A sliver is laid out by its viewport, not by the pipeline. Subclasses implement `performSliverLayout` and paint
/// their content from their leading edge. The viewport places that edge with `SliverParentData.paintOffset` and
/// clips the result to its own bounds. A sliver uses `scrollOffset` to decide what is visible, but it does not shift
/// its own painting.
///
/// Not yet: slivers with sliver children, keep-alive, and cache-extent painting.
open class RenderSliver: RenderObject {
    /// The geometry chosen by the last layout.
    public private(set) var sliverGeometry: SliverGeometry = .zero

    /// The constraints of the last layout, or `nil` before the first one.
    public private(set) var sliverConstraints: SliverConstraints?

    /// Creates a sliver with zero geometry and no constraints.
    public override init() {
        super.init()
    }

    /// Lays out under `constraints` and returns the geometry. Does nothing when the sliver is clean and the
    /// constraints are unchanged. Called by the viewport.
    public final func layoutSliver(_ constraints: SliverConstraints) -> SliverGeometry {
        if !needsLayout && sliverConstraints == constraints {
            return sliverGeometry
        }
        sliverConstraints = constraints
        needsLayout = false
        sliverGeometry = performSliverLayout(constraints)
        markNeedsPaint()
        return sliverGeometry
    }

    /// Chooses the geometry for `constraints`. Subclasses override this. The default has no extent.
    open func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        .zero
    }
}
