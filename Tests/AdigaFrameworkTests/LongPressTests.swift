import AdigaFoundation
import Testing

@testable import AdigaFramework

/// Holds the timer work a long press has asked for, so a test can run it. Main actor only.
@MainActor
private final class PendingTimers {
    private var items: [@MainActor () -> Void] = []

    /// A scheduler with the same shape as `PipelineOwner.scheduleGestureWork`. The delay is ignored.
    func schedule(_ work: @escaping @MainActor () -> Void) {
        items.append(work)
    }

    /// Runs and clears every timer scheduled so far.
    func runAll() {
        let current = items
        items = []
        for work in current {
            work()
        }
    }

    var count: Int { items.count }
}

@Suite("Long press (E13-S2-T3)")
@MainActor
struct LongPressTests {
    @Test func holdingStillLongEnoughFiresTheLongPress() {
        let timers = PendingTimers()
        let arena = GestureArena()
        var fired = 0
        let press = LongPressRecognizer(
            schedule: { _, work in timers.schedule(work) }, onLongPress: { fired += 1 })
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        #expect(timers.count == 1)
        timers.runAll()
        #expect(fired == 1)
    }

    @Test func liftingBeforeTheTimerIsNotALongPress() {
        let timers = PendingTimers()
        let arena = GestureArena()
        var fired = 0
        let press = LongPressRecognizer(
            schedule: { _, work in timers.schedule(work) }, onLongPress: { fired += 1 })
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        press.pointerUp()
        timers.runAll()
        #expect(fired == 0)
    }

    @Test func movingBeyondTheSlopCancelsTheLongPress() {
        let timers = PendingTimers()
        let arena = GestureArena()
        var fired = 0
        let press = LongPressRecognizer(
            schedule: { _, work in timers.schedule(work) }, onLongPress: { fired += 1 })
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        press.pointerMove(to: Offset(dx: 40, dy: 10))
        timers.runAll()
        #expect(fired == 0)
    }

    @Test func aTimerFromAnEarlierPressDoesNothing() {
        let timers = PendingTimers()
        let arena = GestureArena()
        var fired = 0
        let press = LongPressRecognizer(
            schedule: { _, work in timers.schedule(work) }, onLongPress: { fired += 1 })
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        press.pointerUp()
        // A second press starts before the first timer runs. Only the second press's timer may fire.
        let second = GestureArena()
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: second)
        timers.runAll()
        #expect(fired == 1)
    }

    @Test func aLongPressBeatsATapThatIsStillPending() {
        let timers = PendingTimers()
        let arena = GestureArena()
        var taps = 0
        var longPresses = 0
        let tap = TapRecognizer(onTap: { taps += 1 })
        let press = LongPressRecognizer(
            schedule: { _, work in timers.schedule(work) }, onLongPress: { longPresses += 1 })
        tap.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        press.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        timers.runAll()
        tap.pointerUp()
        press.pointerUp()
        #expect(longPresses == 1)
        #expect(taps == 0)
    }
}
