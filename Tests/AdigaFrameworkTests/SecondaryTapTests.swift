import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@Suite("Secondary (right) button taps")
@MainActor
struct SecondaryTapTests {
    private let red = Color(value: 0xFFFF_0000)

    /// A 100 x 100 box at the origin in a 200 x 100 surface, wrapped in the given listener.
    private func mount(_ listener: (any Widget) -> any Widget) -> AppRuntime {
        let box = SizedBox(width: 100, height: 100, child: ColoredBox(color: red))
        let runtime = runApp(
            listener(box), host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    private func secondary(_ phase: PointerPhase, at point: Offset) -> PointerEvent {
        PointerEvent(phase: phase, position: point, button: .secondary)
    }

    @Test func aRightPressAndReleaseOnTheListenerIsASecondaryTap() {
        var secondaryTaps = 0
        let runtime = mount { Listener(onSecondaryTap: { secondaryTaps += 1 }, child: $0) }
        runtime.handlePointerEvent(secondary(.down, at: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(secondary(.up, at: Offset(dx: 50, dy: 50)))
        #expect(secondaryTaps == 1)
        runtime.stop()
    }

    @Test func aRightPressDoesNotStartAPrimaryTap() {
        var primaryTaps = 0
        var secondaryTaps = 0
        let runtime = mount {
            Listener(onTap: { primaryTaps += 1 }, onSecondaryTap: { secondaryTaps += 1 }, child: $0)
        }
        runtime.handlePointerEvent(secondary(.down, at: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(secondary(.up, at: Offset(dx: 50, dy: 50)))
        #expect(primaryTaps == 0)
        #expect(secondaryTaps == 1)
        runtime.stop()
    }

    @Test func aPrimaryTapIsNotASecondaryTap() {
        var primaryTaps = 0
        var secondaryTaps = 0
        let runtime = mount {
            Listener(onTap: { primaryTaps += 1 }, onSecondaryTap: { secondaryTaps += 1 }, child: $0)
        }
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 50)))
        #expect(primaryTaps == 1)
        #expect(secondaryTaps == 0)
        runtime.stop()
    }

    @Test func onlyTheInnermostListenerWithAHandlerGetsTheTap() {
        var outer = 0
        var inner = 0
        let runtime = mount { box in
            Listener(
                onSecondaryTap: { outer += 1 },
                child: Listener(onSecondaryTap: { inner += 1 }, child: box))
        }
        runtime.handlePointerEvent(secondary(.down, at: Offset(dx: 50, dy: 50)))
        runtime.handlePointerEvent(secondary(.up, at: Offset(dx: 50, dy: 50)))
        #expect(inner == 1)
        #expect(outer == 0)
        runtime.stop()
    }

    @Test func aReleaseOutsideTheListenerDoesNotFire() {
        var secondaryTaps = 0
        // Centred in the 200 x 100 surface, so the listener covers x 50 to 150 and the press at x 150 is outside it.
        let runtime = mount { Center(child: Listener(onSecondaryTap: { secondaryTaps += 1 }, child: $0)) }
        runtime.handlePointerEvent(secondary(.down, at: Offset(dx: 190, dy: 50)))
        runtime.handlePointerEvent(secondary(.up, at: Offset(dx: 190, dy: 50)))
        #expect(secondaryTaps == 0)
        runtime.stop()
    }

    @Test func aMiddleButtonReleaseDoesNothing() {
        var primaryTaps = 0
        var secondaryTaps = 0
        let runtime = mount {
            Listener(onTap: { primaryTaps += 1 }, onSecondaryTap: { secondaryTaps += 1 }, child: $0)
        }
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 50), button: .middle))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 50, dy: 50), button: .middle))
        #expect(primaryTaps == 0)
        #expect(secondaryTaps == 0)
        runtime.stop()
    }
}
