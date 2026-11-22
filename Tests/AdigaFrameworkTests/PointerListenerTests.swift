import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Synchronization
import Testing

@testable import AdigaFramework

/// Surface that ignores frames. These tests read the runtime, not the pixels.
private final class QuietSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// Counts how many times a handler ran.
@MainActor
private final class Tally {
    var value = 0
}

/// Count of the most recent build of a `TapCounter`.
@MainActor
private final class CountProbe {
    var count = 0
}

private let red = Color(value: 0xFFFF_0000)
private let green = Color(value: 0xFF00_FF00)

/// Two 50 x 50 halves: the left decrements, the right increments.
@MainActor
private struct TapCounter: ComponentWidget {
    let probe: CountProbe
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        probe.count = count
        return Row(children: [
            Listener(
                onPointerDown: { count -= 1 },
                child: SizedBox(width: 50, height: 50, child: ColoredBox(color: red))
            ),
            Listener(
                onPointerDown: { count += 1 },
                child: SizedBox(width: 50, height: 50, child: ColoredBox(color: green))
            ),
        ])
    }
}

@MainActor
private func makeRuntime(_ app: any Widget, width: Int, height: Int) -> AppRuntime {
    let platform = HeadlessPlatform()
    let surface = QuietSurface(width: width, height: height)
    return runApp(app, host: platform, surface: surface, backend: SoftwareBackend())
}

@MainActor
private func down(_ x: Double, _ y: Double) -> PointerEvent {
    PointerEvent(phase: .down, position: Offset(dx: x, dy: y))
}

@Suite @MainActor struct PointerListenerTests {
    @Test func pointerDownInsideListenerRunsHandlerOnce() {
        let tally = Tally()
        let app = Center(
            child: SizedBox(
                width: 40, height: 40,
                child: Listener(onPointerDown: { tally.value += 1 }, child: ColoredBox(color: red))
            ))
        let runtime = makeRuntime(app, width: 120, height: 80)
        runtime.pumpFrame()

        runtime.handlePointerEvent(down(60, 40))

        #expect(tally.value == 1)
    }

    @Test func pointerUpAndMoveDoNotRunHandler() {
        let tally = Tally()
        let app = Listener(onPointerDown: { tally.value += 1 }, child: ColoredBox(color: red))
        let runtime = makeRuntime(app, width: 60, height: 60)
        runtime.pumpFrame()

        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 10)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 10, dy: 10)))

        #expect(tally.value == 0)
    }

    @Test func pointerOutsideListenerDoesNotRunHandler() {
        let tally = Tally()
        let app = Center(
            child: SizedBox(
                width: 40, height: 40,
                child: Listener(onPointerDown: { tally.value += 1 }, child: ColoredBox(color: red))
            ))
        let runtime = makeRuntime(app, width: 120, height: 80)
        runtime.pumpFrame()

        runtime.handlePointerEvent(down(2, 2))

        #expect(tally.value == 0)
    }

    @Test func hiddenOpacityDoesNotReceivePointerDown() {
        let tally = Tally()
        let app = Center(
            child: SizedBox(
                width: 40, height: 40,
                child: Opacity(
                    opacity: 0,
                    child: Listener(onPointerDown: { tally.value += 1 }, child: ColoredBox(color: red))
                )
            ))
        let runtime = makeRuntime(app, width: 120, height: 80)
        runtime.pumpFrame()

        runtime.handlePointerEvent(down(60, 40))

        #expect(tally.value == 0)
    }

    @Test func listenerStaysInHitPathWhenItsChildIsHit() {
        let app = Listener(onPointerDown: {}, child: ColoredBox(color: red))
        let runtime = makeRuntime(app, width: 60, height: 60)
        runtime.pumpFrame()

        let path = runtime.hitTest(Offset(dx: 30, dy: 30)).path

        #expect(path.contains { $0.target is RenderPointerListener })
    }

    @Test func tapsChangeStateAndRebuildTheCount() {
        let probe = CountProbe()
        let runtime = makeRuntime(TapCounter(probe: probe), width: 100, height: 50)
        runtime.pumpFrame()
        #expect(probe.count == 0)

        runtime.handlePointerEvent(down(75, 25))
        runtime.handlePointerEvent(down(75, 25))
        runtime.handlePointerEvent(down(10, 25))
        #expect(runtime.hasScheduledFrame)

        runtime.pumpFrame()
        #expect(probe.count == 1)
    }
}
