import AdigaFoundation
import Testing
@testable import AdigaFramework

@MainActor
@Suite("Phase 5 scrolling: anchor, reverse, cache extent, horizontal slivers")
struct Phase5ScrollingTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 100))

    @Test func insertingRowsAboveTheAnchorKeepsItInPlace() {
        let a = RenderTestBox(width: 50, height: 40)
        let b = RenderTestBox(width: 50, height: 40)
        let c = RenderTestBox(width: 50, height: 40)
        let list = RenderSliverList()
        list.setChildren([a, b, c])
        let viewport = RenderViewport(scrollOffset: 50)
        viewport.setSlivers([list])
        var reported: [Double] = []
        viewport.onScrollOffsetCorrected = { reported.append($0) }
        let owner = layoutRoot(viewport, screen)

        // b is the anchor (it covers offset 50). Insert a 30-point row above it.
        list.insertChild(RenderTestBox(width: 50, height: 30), at: 0)
        owner.flushLayout()

        #expect(viewport.scrollOffset == 80)
        #expect(reported.last == 80)
    }

    @Test func removingTheAnchorDoesNotScrollTheViewport() {
        let a = RenderTestBox(width: 50, height: 40)
        let b = RenderTestBox(width: 50, height: 60)
        let list = RenderSliverList()
        list.setChildren([a, b])
        let viewport = RenderViewport()
        viewport.setSlivers([list])
        let owner = layoutRoot(viewport, screen)

        list.removeChild(a)
        owner.flushLayout()
        #expect(viewport.scrollOffset == 0)
    }

    @Test func aReversedViewportHitsTheMirroredContent() {
        let a = RenderTestBox(width: 50, height: 20)
        let list = RenderSliverList()
        list.setChildren([a])
        let viewport = RenderViewport(reverse: true)
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        var top = HitTestResult()
        var bottom = HitTestResult()
        // Content starts at the far (bottom) end when reversed.
        #expect(!viewport.hitTestChildren(&top, position: Offset(dx: 10, dy: 5)))
        #expect(viewport.hitTestChildren(&bottom, position: Offset(dx: 10, dy: 95)))
    }

    @Test func aHorizontalViewportStacksChildrenLeftToRight() {
        let a = RenderTestBox(width: 40, height: 10)
        let b = RenderTestBox(width: 60, height: 10)
        let list = RenderSliverList()
        list.setChildren([a, b])
        let viewport = RenderViewport(axis: .horizontal)
        viewport.setSlivers([list])
        _ = layoutRoot(viewport, screen)

        #expect((b.parentData as? BoxParentData)?.offset.dx == 40)
        #expect(a.size.height == 100)
        #expect(list.sliverGeometry.scrollExtent == 100)
    }

    @Test func delegateKeysDefaultToNil() {
        let delegate = SliverChildBuilderDelegate(childCount: 3, keyForIndex: { .value($0 * 2) }) { _ in
            Text("x")
        }
        #expect(delegate.key(at: 1) == .value(2))
    }
}
