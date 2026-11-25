import AdigaFoundation
import AdigaPlatform
import Testing
@testable import AdigaFramework

@Suite("Scroll physics (E14-S2-T2)")
struct ScrollPhysicsTests {
    @Test func clampKeepsAnOffsetInsideTheRange() {
        let physics = ScrollPhysics()
        #expect(physics.clamp(50, maxScrollExtent: 200) == 50)
        #expect(physics.clamp(-10, maxScrollExtent: 200) == 0)
        #expect(physics.clamp(999, maxScrollExtent: 200) == 200)
    }

    @Test func aContentThatFitsHasNoScrollRange() {
        #expect(ScrollPhysics().clamp(40, maxScrollExtent: 0) == 0)
        #expect(ScrollPhysics().clamp(40, maxScrollExtent: -5) == 0)
    }
}

@Suite("Scroll input (E14-S2-T3)")
@MainActor
struct ScrollInputTests {
    private let screen = BoxConstraints.tight(Size(width: 200, height: 100))

    private func makeViewport() -> RenderViewport {
        let viewport = RenderViewport()
        let list = RenderSliverList()
        list.setChildren([RenderTestBox(width: 50, height: 150), RenderTestBox(width: 50, height: 150)])
        viewport.setSlivers([list])
        return viewport
    }

    @Test func aScrollEventReachesTheScrollHandlerWithItsDelta() {
        var received: [Offset] = []
        let listener = RenderPointerListener(onScroll: { received.append($0) })
        listener.handle(PointerEvent(phase: .scroll, position: .zero, scrollDelta: Offset(dx: 0, dy: -30)))

        #expect(received == [Offset(dx: 0, dy: -30)])
    }

    @Test func scrollAndPointerDownAreRoutedSeparately() {
        var downs = 0
        var scrolls = 0
        let listener = RenderPointerListener(
            onPointerDown: { downs += 1 },
            onScroll: { _ in scrolls += 1 })
        listener.handle(PointerEvent(phase: .down, position: .zero))
        listener.handle(PointerEvent(phase: .scroll, position: .zero, scrollDelta: Offset(dx: 0, dy: 5)))
        listener.handle(PointerEvent(phase: .move, position: .zero))

        #expect(downs == 1)
        #expect(scrolls == 1)
    }

    @Test func scrollByMovesTheAttachedViewportAndClampsAtTheEnd() {
        let controller = ScrollController()
        let viewport = makeViewport()
        controller.attach(viewport)
        _ = layoutRoot(viewport, screen)

        controller.scrollBy(70)
        #expect(controller.offset == 70)
        #expect(viewport.scrollOffset == 70)

        controller.scrollBy(1000)
        #expect(controller.offset == 200)
        #expect(viewport.scrollOffset == 200)

        controller.scrollBy(-1000)
        #expect(controller.offset == 0)
    }
}
