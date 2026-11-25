import AdigaFoundation
import Testing

@testable import AdigaFramework

/// Holds the wait timers a double-tap detector has asked for, so a test can run them. Main actor only.
@MainActor
private final class DoubleTapTimers {
    private var items: [@MainActor () -> Void] = []

    func schedule(_ work: @escaping @MainActor () -> Void) {
        items.append(work)
    }

    func runAll() {
        let current = items
        items = []
        for work in current {
            work()
        }
    }
}

@Suite("Double tap (E13-S2-T4)")
@MainActor
struct DoubleTapTests {
    @Test func aSingleTapWithoutADoubleTapHandlerFiresAtOnce() {
        var taps = 0
        let detector = DoubleTapDetector(schedule: nil, onTap: { taps += 1 })
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        #expect(taps == 1)
    }

    @Test func aSingleTapWaitsForTheIntervalThenFires() {
        let timers = DoubleTapTimers()
        var taps = 0
        var doubles = 0
        let detector = DoubleTapDetector(
            schedule: { _, work in timers.schedule(work) }, onTap: { taps += 1 }, onDoubleTap: { doubles += 1 })
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        #expect(taps == 0)
        timers.runAll()
        #expect(taps == 1)
        #expect(doubles == 0)
    }

    @Test func twoCloseTapsFireOneDoubleTapAndNoSingleTap() {
        let timers = DoubleTapTimers()
        var taps = 0
        var doubles = 0
        let detector = DoubleTapDetector(
            schedule: { _, work in timers.schedule(work) }, onTap: { taps += 1 }, onDoubleTap: { doubles += 1 })
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        detector.tapRecognised(at: Offset(dx: 12, dy: 11))
        #expect(doubles == 1)
        timers.runAll()
        #expect(taps == 0)
        #expect(doubles == 1)
    }

    @Test func twoTapsFarApartAreTwoSingleTaps() {
        let timers = DoubleTapTimers()
        var taps = 0
        var doubles = 0
        let detector = DoubleTapDetector(
            schedule: { _, work in timers.schedule(work) }, onTap: { taps += 1 }, onDoubleTap: { doubles += 1 })
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        detector.tapRecognised(at: Offset(dx: 200, dy: 10))
        timers.runAll()
        #expect(doubles == 0)
        // The first tap's wait was replaced, so only the second tap's wait fires.
        #expect(taps == 1)
    }

    @Test func aThirdCloseTapStartsANewWait() {
        let timers = DoubleTapTimers()
        var taps = 0
        var doubles = 0
        let detector = DoubleTapDetector(
            schedule: { _, work in timers.schedule(work) }, onTap: { taps += 1 }, onDoubleTap: { doubles += 1 })
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        detector.tapRecognised(at: Offset(dx: 10, dy: 10))
        timers.runAll()
        #expect(doubles == 1)
        #expect(taps == 1)
    }
}
