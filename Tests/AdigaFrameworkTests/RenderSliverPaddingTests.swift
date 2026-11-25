import AdigaFoundation
import Testing
@testable import AdigaFramework

@Suite("Sliver adapter and padding (E14-S1-T5)")
struct RenderSliverPaddingTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 100))

    private func topOf(_ child: RenderBox) -> Double? {
        (child.parentData as? BoxParentData)?.offset.dy
    }

    @Test func toBoxAdapterSizesItsChildToTheWidthAndReportsItsHeight() {
        let box = RenderTestBox(width: 50, height: 70)
        let adapter = RenderSliverToBoxAdapter()
        adapter.setChild(box)
        let viewport = RenderViewport()
        viewport.setSlivers([adapter])
        _ = layoutRoot(viewport, screen)

        #expect(box.size == Size(width: 200, height: 70))
        #expect(adapter.sliverGeometry.scrollExtent == 70)
        #expect(adapter.sliverGeometry.paintExtent == 70)
    }

    @Test func toBoxAdapterWithNoChildHasNoExtent() {
        let adapter = RenderSliverToBoxAdapter()
        let viewport = RenderViewport()
        viewport.setSlivers([adapter])
        _ = layoutRoot(viewport, screen)

        #expect(adapter.sliverGeometry == .zero)
    }

    @Test func paddingAddsTheTopAndBottomInsetsToTheScrollExtent() {
        let inner = RenderSliverToBoxAdapter()
        inner.setChild(RenderTestBox(width: 50, height: 40))
        let padding = RenderSliverPadding(padding: EdgeInsets(top: 10, left: 0, bottom: 20, right: 0))
        padding.setChild(inner)
        let viewport = RenderViewport()
        viewport.setSlivers([padding])
        _ = layoutRoot(viewport, screen)

        #expect(padding.sliverGeometry.scrollExtent == 70)
        #expect(padding.sliverGeometry.paintExtent == 70)
        #expect(inner.sliverGeometry.scrollExtent == 40)
    }

    @Test func leftAndRightInsetsNarrowTheChildsCrossAxis() {
        let box = RenderTestBox(width: 50, height: 40)
        let inner = RenderSliverToBoxAdapter()
        inner.setChild(box)
        let padding = RenderSliverPadding(padding: EdgeInsets(top: 0, left: 15, bottom: 0, right: 25))
        padding.setChild(inner)
        let viewport = RenderViewport()
        viewport.setSlivers([padding])
        _ = layoutRoot(viewport, screen)

        #expect(box.size.width == 160)
    }

    @Test func scrollingPastTheTopInsetUsesOnlyTheRemainingPaintSpace() {
        let inner = RenderSliverToBoxAdapter()
        inner.setChild(RenderTestBox(width: 50, height: 40))
        let padding = RenderSliverPadding(padding: EdgeInsets(top: 10, left: 0, bottom: 0, right: 0))
        padding.setChild(inner)
        let viewport = RenderViewport(scrollOffset: 30)
        viewport.setSlivers([padding])
        _ = layoutRoot(viewport, screen)

        // The padding is scrolled 30 points: 20 of the 50 points of content remain.
        #expect(padding.sliverGeometry.paintExtent == 20)
        #expect(inner.sliverGeometry.scrollExtent == 40)
        #expect(inner.sliverConstraints?.scrollOffset == 20)
    }

    @Test func aPaddingWithNoChildOnlyTakesUpItsInsets() {
        let padding = RenderSliverPadding(padding: EdgeInsets(top: 5, left: 0, bottom: 5, right: 0))
        let viewport = RenderViewport()
        viewport.setSlivers([padding])
        _ = layoutRoot(viewport, screen)

        #expect(padding.sliverGeometry.scrollExtent == 10)
        #expect(padding.child == nil)
    }
}
