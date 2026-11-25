import AdigaFoundation
import Testing
@testable import AdigaFramework

@Suite("Scroll position and controller (E14-S2-T1)")
@MainActor
struct ScrollControllerTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 100))

    private func makeViewport() -> RenderViewport {
        let viewport = RenderViewport()
        let list = RenderSliverList()
        list.setChildren([RenderTestBox(width: 50, height: 150), RenderTestBox(width: 50, height: 150)])
        viewport.setSlivers([list])
        return viewport
    }

    @Test func positionStartsAtTheInitialOffsetAndNotifiesOnlyOnChange() {
        let position = ScrollPosition(pixels: 10)
        var notifications = 0
        _ = position.addListener { notifications += 1 }

        #expect(position.pixels == 10)
        position.setPixels(10)
        #expect(notifications == 0)
        position.setPixels(25)
        #expect(position.pixels == 25)
        #expect(notifications == 1)
    }

    @Test func attachingGivesTheViewportTheCurrentOffset() {
        let controller = ScrollController(initialScrollOffset: 40)
        let viewport = makeViewport()
        controller.attach(viewport)

        #expect(viewport.scrollOffset == 40)
        #expect(controller.hasClients)
    }

    @Test func jumpToMovesThePositionAndTheViewport() {
        let controller = ScrollController()
        let viewport = makeViewport()
        controller.attach(viewport)
        _ = layoutRoot(viewport, screen)
        controller.jumpTo(120)

        #expect(controller.offset == 120)
        #expect(controller.position.pixels == 120)
        #expect(viewport.scrollOffset == 120)
    }

    @Test func maxScrollExtentComesFromTheLastLayout() {
        let controller = ScrollController()
        let viewport = makeViewport()
        controller.attach(viewport)
        _ = layoutRoot(viewport, screen)

        // 300 points of content in a 100 point viewport.
        #expect(controller.maxScrollExtent == 200)
    }

    @Test func detachedControllerKeepsItsOffsetAndHasNoExtent() {
        let controller = ScrollController()
        let viewport = makeViewport()
        controller.attach(viewport)
        _ = layoutRoot(viewport, screen)
        controller.jumpTo(50)
        controller.detach()
        controller.jumpTo(80)

        #expect(!controller.hasClients)
        #expect(controller.offset == 80)
        #expect(controller.maxScrollExtent == 0)
        #expect(viewport.scrollOffset == 50)
    }
}
