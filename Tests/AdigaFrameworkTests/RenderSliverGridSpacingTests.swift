import AdigaFoundation
import Testing
@testable import AdigaFramework

/// Grid spacing, aspect-ratio cells and per-child heights (core widget plan, Phase 5: P5-3).
@MainActor
@Suite("Sliver grid spacing (P5-3)")
struct RenderSliverGridSpacingTests {
    private let screen = BoxConstraints.tight(Size(width: 210, height: 200))

    private func originOf(_ child: RenderBox) -> Offset? {
        (child.parentData as? BoxParentData)?.offset
    }

    @Test func spacingSitsBetweenCellsNotAtTheEdges() {
        // 210 wide, 2 columns, 10 between them: each cell is 100 wide.
        let cells = (0..<4).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(
            crossAxisCount: 2, mainAxisExtent: 30, crossAxisSpacing: 10, mainAxisSpacing: 5)
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        #expect(cells[0].size == Size(width: 100, height: 30))
        #expect(originOf(cells[1]) == Offset(dx: 110, dy: 0))
        // The second row starts after one row and one main-axis gap.
        #expect(originOf(cells[2]) == Offset(dx: 0, dy: 35))
    }

    @Test func aspectRatioSetsTheRowHeightFromTheCellWidth() {
        // With no spacing, two columns in 210 points are 105 wide, so at ratio 2 the cells are 52.5 tall.
        let cells = (0..<2).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30, childAspectRatio: 2)
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        #expect(cells[0].size == Size(width: 105, height: 52.5))
    }

    @Test func childHeightsGiveEachCellItsOwnHeightAndARowItsTallestCell() {
        // Row 0 holds children 0 and 1 (heights 20 and 40), so it is 40 tall. Row 1 holds child 2 (height 10).
        let cells = (0..<3).map { _ in RenderTestBox(width: 10, height: 10) }
        let grid = RenderSliverGrid(crossAxisCount: 2, mainAxisExtent: 30, childHeights: [20, 40, 10])
        grid.setChildren(cells)
        let viewport = RenderViewport()
        viewport.setSlivers([grid])
        _ = layoutRoot(viewport, screen)

        #expect(cells[0].size.height == 20)
        #expect(cells[1].size.height == 40)
        #expect(originOf(cells[2]) == Offset(dx: 0, dy: 40))
    }
}
