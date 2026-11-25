import AdigaFoundation
import Testing
@testable import AdigaFramework

@Suite("Sliver list layout (E14-S1-T3)")
struct RenderSliverListTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 100))

    private func topOf(_ child: RenderBox) -> Double? {
        (child.parentData as? BoxParentData)?.offset.dy
    }

    @Test func childrenAreStackedAtTheFullWidthAndTheirOwnHeights() {
        let a = RenderTestBox(width: 50, height: 40)
        let b = RenderTestBox(width: 50, height: 60)
        let c = RenderTestBox(width: 50, height: 50)
        let list = RenderSliverList()
        list.setChildren([a, b, c])
        let viewport = RenderViewport()
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        #expect(a.size == Size(width: 200, height: 40))
        #expect(topOf(a) == 0)
        #expect(topOf(b) == 40)
        #expect(topOf(c) == 100)
        #expect(list.sliverGeometry.scrollExtent == 150)
        #expect(list.sliverGeometry.paintExtent == 100)
        #expect(viewport.maxScrollExtent == 50)
    }

    @Test func scrollingKeepsThePaintExtentWithinTheViewport() {
        let a = RenderTestBox(width: 50, height: 40)
        let b = RenderTestBox(width: 50, height: 60)
        let c = RenderTestBox(width: 50, height: 50)
        let list = RenderSliverList()
        list.setChildren([a, b, c])
        let viewport = RenderViewport(scrollOffset: 50)
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        // 150 points of content, 50 scrolled past: 100 remain, which fills the viewport.
        #expect(list.sliverGeometry.paintExtent == 100)
        #expect(topOf(b) == 40)
        #expect(viewport.maxScrollExtent == 50)
    }

    @Test func anEmptyListHasNoExtent() {
        let list = RenderSliverList()
        let viewport = RenderViewport()
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        #expect(list.sliverGeometry == .zero)
        #expect(viewport.maxScrollExtent == 0)
    }

    @Test func removingAChildRestacksTheRest() {
        let a = RenderTestBox(width: 50, height: 40)
        let b = RenderTestBox(width: 50, height: 60)
        let list = RenderSliverList()
        list.setChildren([a, b])
        let viewport = RenderViewport()
        viewport.setSlivers([list])
        let owner = layoutRoot(viewport, screen)

        list.removeChild(a)
        owner.flushLayout()
        #expect(list.children.count == 1)
        #expect(topOf(b) == 0)
        #expect(list.sliverGeometry.scrollExtent == 60)
    }
}
