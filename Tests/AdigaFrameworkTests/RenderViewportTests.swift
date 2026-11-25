import AdigaFoundation
import Testing
@testable import AdigaFramework

/// A sliver of fixed scroll extent. Its visible part is what is left after `scrollOffset`, within the paint space.
final class FixedExtentSliver: RenderSliver {
    let extent: Double

    init(extent: Double) {
        self.extent = extent
        super.init()
    }

    override func performSliverLayout(_ constraints: SliverConstraints) -> SliverGeometry {
        let visible = Swift.min(Swift.max(extent - constraints.scrollOffset, 0), constraints.remainingPaintExtent)
        return SliverGeometry(scrollExtent: extent, paintExtent: visible, maxPaintExtent: extent)
    }
}

@Suite("Viewport layout (E14-S1-T2)")
struct RenderViewportTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 300))

    @Test func slidersStackAndTheViewportReportsNoScrollWhenContentFits() {
        let first = FixedExtentSliver(extent: 100)
        let second = FixedExtentSliver(extent: 150)
        let viewport = RenderViewport()
        viewport.setSlivers([first, second])
        _ = layoutRoot(viewport, screen)

        #expect(viewport.size == Size(width: 200, height: 300))
        #expect(paintOffset(first) == 0)
        #expect(paintOffset(second) == 100)
        #expect(second.sliverGeometry.paintExtent == 150)
        #expect(viewport.maxScrollExtent == 0)
    }

    @Test func scrollingMovesSliversUpAndCapsTheVisibleExtent() {
        let first = FixedExtentSliver(extent: 200)
        let second = FixedExtentSliver(extent: 300)
        let viewport = RenderViewport(scrollOffset: 120)
        viewport.setSlivers([first, second])
        _ = layoutRoot(viewport, screen)

        // The first sliver is 120 points scrolled: 80 of it still shows, starting above the top.
        #expect(paintOffset(first) == -120)
        #expect(first.sliverGeometry.paintExtent == 80)
        // The second sliver starts 80 points into the viewport and fills the rest of it.
        #expect(paintOffset(second) == 80)
        #expect(second.sliverGeometry.paintExtent == 220)
        #expect(viewport.maxScrollExtent == 200)
    }

    @Test func changingTheScrollOffsetRelayoutsTheSlivers() {
        let first = FixedExtentSliver(extent: 200)
        let second = FixedExtentSliver(extent: 300)
        let viewport = RenderViewport()
        viewport.setSlivers([first, second])
        let owner = layoutRoot(viewport, screen)
        #expect(paintOffset(second) == 200)

        viewport.scrollOffset = 120
        owner.flushLayout()
        #expect(paintOffset(second) == 80)
        #expect(second.sliverGeometry.paintExtent == 220)
    }

    @Test func aSliverThatIsScrolledPastIsLaidOutWithNoPaintExtent() {
        let first = FixedExtentSliver(extent: 100)
        let second = FixedExtentSliver(extent: 500)
        let viewport = RenderViewport(scrollOffset: 400)
        viewport.setSlivers([first, second])
        _ = layoutRoot(viewport, screen)

        #expect(first.sliverGeometry.paintExtent == 0)
        #expect(first.sliverGeometry.scrollExtent == 100)
        #expect(second.sliverGeometry.scrollExtent == 500)
        // The second sliver is 300 points scrolled (400 - 100), so its last 200 points are visible.
        #expect(second.sliverGeometry.paintExtent == 200)
    }

    @Test func insertingAndRemovingSliversKeepsLayoutInSync() {
        let first = FixedExtentSliver(extent: 100)
        let second = FixedExtentSliver(extent: 100)
        let viewport = RenderViewport()
        viewport.setSlivers([first])
        let owner = layoutRoot(viewport, screen)

        viewport.insertChild(second, at: 0)
        owner.flushLayout()
        #expect(viewport.slivers.map { ObjectIdentifier($0) } == [ObjectIdentifier(second), ObjectIdentifier(first)])
        #expect(paintOffset(second) == 0)
        #expect(paintOffset(first) == 100)

        viewport.removeChild(second)
        owner.flushLayout()
        #expect(viewport.slivers.count == 1)
        #expect(paintOffset(first) == 0)
    }

    @Test func unboundedAxesFallBackToTheMinimumSize() {
        let viewport = RenderViewport()
        viewport.setSlivers([FixedExtentSliver(extent: 100)])
        _ = layoutRoot(viewport, BoxConstraints(minWidth: 40, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity))

        #expect(viewport.size == Size(width: 40, height: 0))
    }

    private func paintOffset(_ sliver: RenderSliver) -> Double? {
        (sliver.parentData as? SliverParentData)?.paintOffset
    }
}
