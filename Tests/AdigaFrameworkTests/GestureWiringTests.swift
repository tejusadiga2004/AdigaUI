import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@Suite("Listener gestures on screen (E13-S2-T2, T5)")
@MainActor
struct GestureWiringTests {
    private let red = Color(value: 0xFFFF_0000)

    /// A 100 x 100 red box in a 200 x 100 surface, with the given listener handlers.
    private func mount(
        onTap: (@MainActor () -> Void)? = nil,
        onDrag: (@MainActor (Double) -> Void)? = nil,
        onDragEnd: (@MainActor () -> Void)? = nil
    ) -> AppRuntime {
        let app = Listener(
            onTap: onTap,
            onVerticalDragUpdate: onDrag,
            onVerticalDragEnd: onDragEnd,
            child: SizedBox(width: 100, height: 100, child: ColoredBox(color: red)))
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    @Test func aStillPressOnTheListenerIsATap() {
        var taps = 0
        let runtime = mount(onTap: { taps += 1 })
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 50)))
        #expect(taps == 1)
        runtime.stop()
    }

    @Test func aDragKeepsReportingWhenThePointerLeavesTheListener() {
        var deltas: [Double] = []
        var ended = false
        let runtime = mount(onDrag: { deltas.append($0) }, onDragEnd: { ended = true })

        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 50, dy: 60)))
        // The first update carries the whole distance moved so far.
        #expect(deltas == [10])

        // 400 is far below the 100-point listener: moves still reach it because it captured the pointer.
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 50, dy: 400)))
        #expect(deltas == [10, 340])

        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 400)))
        #expect(ended)
        runtime.stop()
    }

    @Test func aDragThatMovesPastTheSlopIsNotATap() {
        var taps = 0
        var deltas: [Double] = []
        let runtime = mount(onTap: { taps += 1 }, onDrag: { deltas.append($0) })
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 50, dy: 80)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 80)))
        #expect(taps == 0)
        #expect(deltas == [30])
        runtime.stop()
    }
}
