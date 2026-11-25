import AdigaFoundation
import Testing
@testable import AdigaFramework

@Suite("Sliver grid layout (E14-S1-T4)")
struct RenderSliverGridTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 50))

    private func originOf(_ child: RenderBox) -> Offset? {
        (child.parentData as? BoxParentData)?.offset
    }

    @Test func childrenFillCellsRowByRow() {
        let cells = (0..<5).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30)
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        #expect(cells[0].size == Size(width: 100, height: 30))
        #expect(originOf(cells[0]) == Offset(dx: 0, dy: 0))
        #expect(originOf(cells[1]) == Offset(dx: 100, dy: 0))
        #expect(originOf(cells[2]) == Offset(dx: 0, dy: 30))
        #expect(originOf(cells[4]) == Offset(dx: 0, dy: 60))
    }

    @Test func aPartialLastRowStillCountsAsARow() {
        let cells = (0..<3).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30)
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        #expect(grid.sliverGeometry.scrollExtent == 60)
    }

    @Test func paintExtentIsCappedByTheViewportAndScrollingIsReported() {
        let cells = (0..<6).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30)
        grid.setChildren(cells)
        let viewport = RenderViewport(scrollOffset: 30)
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        // Three rows of 30 points: 90 in total, 30 scrolled past, 50 fill the viewport.
        #expect(grid.sliverGeometry.scrollExtent == 90)
        #expect(grid.sliverGeometry.paintExtent == 50)
        #expect(viewport.maxScrollExtent == 40)
    }

    @Test func changingTheColumnCountRelayoutsTheCells() {
        let cells = (0..<4).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30)
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        let owner = layoutRoot(viewport, screen)
        #expect(originOf(cells[2]) == Offset(dx: 0, dy: 30))

        grid.crossAxisCount = 4
        owner.flushLayout()
        #expect(originOf(cells[2]) == Offset(dx: 100, dy: 0))
        #expect(cells[2].size == Size(width: 50, height: 30))
        #expect(grid.sliverGeometry.scrollExtent == 30)
    }
}
