import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@Suite("Pinch and GestureDetector (E13-S2-T6, T7)")
@MainActor
struct GestureDetectorTests {
    private let red = Color(value: 0xFFFF_0000)

    /// A 100 x 100 red box in a 200 x 100 surface, wrapped by `wrap`.
    private func mount(_ wrap: (any Widget) -> any Widget) -> AppRuntime {
        let box = SizedBox(width: 100, height: 100, child: ColoredBox(color: red))
        let runtime = runApp(
            wrap(box), host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    @Test func aPinchStepReachesTheListenerUnderThePointerWithItsChange() {
        var received: [Double] = []
        let runtime = mount { child in
            Listener(onMagnify: { received.append($0) }, child: child)
        }
        runtime.handlePointerEvent(PointerEvent(phase: .magnify, position: Offset(dx: 50, dy: 50), magnification: 0.2))
        #expect(received == [0.2])
        runtime.stop()
    }

    @Test func aPinchOutsideEveryListenerIsIgnored() {
        var received: [Double] = []
        let runtime = mount { child in
            Listener(onMagnify: { received.append($0) }, child: child)
        }
        // The root listener fills the 200 x 100 surface under tight constraints, so probe a point off the surface.
        runtime.handlePointerEvent(PointerEvent(phase: .magnify, position: Offset(dx: 250, dy: 50), magnification: 0.2))
        #expect(received.isEmpty)
        runtime.stop()
    }

    @Test func aGestureDetectorReportsATapOnItsChild() {
        var taps = 0
        let runtime = mount { child in
            GestureDetector(onTap: { taps += 1 }, child: child)
        }
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 50)))
        #expect(taps == 1)
        runtime.stop()
    }

    @Test func aGestureDetectorReportsAVerticalDrag() {
        var deltas: [Double] = []
        let runtime = mount { child in
            GestureDetector(onVerticalDragUpdate: { deltas.append($0) }, child: child)
        }
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 50, dy: 70)))
        #expect(deltas == [20])
        runtime.stop()
    }
}
