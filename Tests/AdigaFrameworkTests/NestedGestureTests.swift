import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class NestedSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// What the nested listeners reported.
@MainActor
private final class NestedHits {
    var outerTaps = 0
    var innerTaps = 0
    var outerDrags: [Double] = []
}

/// An outer 200 x 100 listener around a 100 x 50 inner listener at the top left. Points (10, 10) are inside both,
/// and (150, 10) is only inside the outer one.
@MainActor
private func nestedListeners(_ hits: NestedHits, innerTaps: Bool, outerDrags: Bool) -> any Widget {
    var outerDrag: (@MainActor (Double) -> Void)?
    if outerDrags {
        outerDrag = { hits.outerDrags.append($0) }
    }
    var innerTap: (@MainActor () -> Void)?
    if innerTaps {
        innerTap = { hits.innerTaps += 1 }
    }
    let inner = Listener(
        onTap: innerTap,
        child: SizedBox(width: 100, height: 50, child: ColoredBox(color: Color(value: 0xFF00_FF00))))
    // Positioned keeps the inner listener to its own 100 x 50 corner; under tight constraints it would fill the window.
    return Listener(
        onTap: { hits.outerTaps += 1 },
        onVerticalDragUpdate: outerDrag,
        child: Stack(children: [Positioned(left: 0, top: 0, width: 100, height: 50, child: inner)]))
}

@MainActor
private func mount(_ app: any Widget) -> AppRuntime {
    runApp(
        app, host: HeadlessPlatform(), surface: NestedSurface(width: 200, height: 100), backend: SoftwareBackend())
}

@Suite @MainActor struct NestedGestureTests {
    @Test func theInnerTapWinsOverTheOuterTap() {
        let hits = NestedHits()
        let runtime = mount(nestedListeners(hits, innerTaps: true, outerDrags: false))
        _ = runtime.pumpFrame()
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 10)))
        #expect(hits.innerTaps == 1)
        #expect(hits.outerTaps == 0)
        runtime.stop()
    }

    @Test func aTapOutsideTheInnerListenerGoesToTheOuterOne() {
        let hits = NestedHits()
        let runtime = mount(nestedListeners(hits, innerTaps: true, outerDrags: false))
        _ = runtime.pumpFrame()
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 150, dy: 10)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 150, dy: 10)))
        #expect(hits.innerTaps == 0)
        #expect(hits.outerTaps == 1)
        runtime.stop()
    }

    @Test func theOuterTapFiresWhenTheInnerListenerHasNoTapHandler() {
        let hits = NestedHits()
        let runtime = mount(nestedListeners(hits, innerTaps: false, outerDrags: false))
        _ = runtime.pumpFrame()
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 10)))
        #expect(hits.outerTaps == 1)
        #expect(hits.innerTaps == 0)
        runtime.stop()
    }

    @Test func aDragOnTheOuterListenerBeatsAPendingInnerTap() {
        let hits = NestedHits()
        let runtime = mount(nestedListeners(hits, innerTaps: true, outerDrags: true))
        _ = runtime.pumpFrame()
        _ = runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 10, dy: 40)))
        _ = runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 40)))
        #expect(hits.innerTaps == 0)
        #expect(hits.outerTaps == 0)
        #expect(hits.outerDrags == [30])
        runtime.stop()
    }
}
