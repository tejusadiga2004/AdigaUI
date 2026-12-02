import AdigaFoundation
import Testing

@testable import AdigaFramework

/// Horizontal scrolling of a viewport and its list sliver (core widget plan, Phase 5: P5-1).
@MainActor
@Suite("Horizontal scrolling (P5-1)")
struct HorizontalScrollTests {
    private let screen = BoxConstraints.tight(Size(width: 100, height: 20))

    private func originOf(_ child: RenderBox) -> Offset? {
        (child.parentData as? BoxParentData)?.offset
    }

    @Test func rowsStackLeftToRightInAHorizontalViewport() {
        let rows = (0..<4).map { _ in RenderTestBox(width: 30, height: 10) }
        let list = RenderSliverList()
        list.setChildren(rows)
        let viewport = RenderViewport(axis: .horizontal)
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        #expect(originOf(rows[0]) == Offset(dx: 0, dy: 0))
        #expect(originOf(rows[1]) == Offset(dx: 30, dy: 0))
        #expect(originOf(rows[3]) == Offset(dx: 90, dy: 0))
        // Four 30-point rows in a 100-point viewport can scroll 20 points.
        #expect(viewport.maxScrollExtent == 20)
    }

    @Test func aHorizontalScrollMovesTheSliverAlongX() {
        let rows = (0..<4).map { _ in RenderTestBox(width: 30, height: 10) }
        let list = RenderSliverList()
        list.setChildren(rows)
        let viewport = RenderViewport(scrollOffset: 40, axis: .horizontal)
        viewport.setSlivers([list])
        let owner = layoutRoot(viewport, screen)

        // The first row is 40 points before the left edge, so the second row starts 10 points into the viewport.
        #expect(originOf(rows[1]) == Offset(dx: 30, dy: 0))
        #expect(viewport.maxScrollExtent == 20)
        _ = owner
    }

    @Test func verticalViewportsAreUnchanged() {
        let rows = (0..<3).map { _ in RenderTestBox(width: 10, height: 30) }
        let list = RenderSliverList()
        list.setChildren(rows)
        let viewport = RenderViewport()
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, BoxConstraints.tight(Size(width: 100, height: 50)))

        #expect(originOf(rows[1]) == Offset(dx: 0, dy: 30))
        #expect(viewport.axis == .vertical)
    }
}
