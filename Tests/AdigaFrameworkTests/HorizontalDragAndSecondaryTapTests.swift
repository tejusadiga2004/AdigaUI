import AdigaFoundation
@testable import AdigaFramework
import AdigaPlatform
import AdigaTesting
import Testing

/// Records what a listener's handlers received.
@MainActor
private final class DragLog {
    var updates: [Double] = []
    var ended = 0
    var secondary: [Offset] = []
}

@MainActor
@Suite struct HorizontalDragAndSecondaryTapTests {
    @Test func aHorizontalDragReportsItsDeltasAndEnds() {
        let log = DragLog()
        let tester = WidgetTester(Listener(
            onHorizontalDragUpdate: { log.updates.append($0) },
            onHorizontalDragEnd: { log.ended += 1 },
            child: SizedBox(width: 100, height: 20)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 30, dy: 10)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 40, dy: 10)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 40, dy: 10)))
        // The first update carries the whole distance so far (20 points), then each move's own change.
        #expect(log.updates == [20, 10])
        #expect(log.ended == 1)
    }

    @Test func aVerticalMovementDoesNotStartAHorizontalDrag() {
        let log = DragLog()
        let tester = WidgetTester(Listener(
            onHorizontalDragUpdate: { log.updates.append($0) },
            child: SizedBox(width: 100, height: 60)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 10, dy: 40)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 40)))
        #expect(log.updates.isEmpty)
    }

    @Test func aSecondaryReleaseReportsItsWindowPosition() {
        let log = DragLog()
        let tester = WidgetTester(Listener(
            onSecondaryTapAt: { log.secondary.append($0) },
            child: SizedBox(width: 100, height: 50)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 40, dy: 20), button: .secondary))
        #expect(log.secondary == [Offset(dx: 40, dy: 20)])
    }
}
