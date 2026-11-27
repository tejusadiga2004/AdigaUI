#if os(Windows)
import AdigaPlatform
import Testing

@testable import AdigaWin32

@Suite struct MouseLeaveTrackerTests {
    @Test func firstMoveAsksForALeaveMessage() {
        var tracker = MouseLeaveTracker()
        let asked = tracker.noteMove()
        #expect(asked)
        #expect(tracker.isTracking)
    }

    @Test func laterMovesInTheSameStayDoNotAskAgain() {
        var tracker = MouseLeaveTracker()
        _ = tracker.noteMove()
        let second = tracker.noteMove()
        let third = tracker.noteMove()
        #expect(!second)
        #expect(!third)
    }

    @Test func leavingRearmsTheNextStay() {
        var tracker = MouseLeaveTracker()
        _ = tracker.noteMove()
        tracker.noteLeave()
        #expect(!tracker.isTracking)
        let asked = tracker.noteMove()
        #expect(asked)
    }

    @Test func leaveWithoutAStayIsHarmless() {
        var tracker = MouseLeaveTracker()
        tracker.noteLeave()
        #expect(!tracker.isTracking)
        let asked = tracker.noteMove()
        #expect(asked)
    }
}

@Suite struct Win32WheelRulesTests {
    @Test func oneNotchIsFortyPoints() {
        #expect(Win32WheelRules.points(forWheelDelta: 120) == 40)
        #expect(Win32WheelRules.points(forWheelDelta: -120) == -40)
    }

    @Test func partialNotchesScale() {
        #expect(Win32WheelRules.points(forWheelDelta: 60) == 20)
        #expect(Win32WheelRules.points(forWheelDelta: 240) == 80)
    }

    @Test func zeroIsZero() {
        #expect(Win32WheelRules.points(forWheelDelta: 0) == 0)
    }
}
@Suite struct Win32ActivationRulesTests {
    @Test func inactiveMeansInactive() {
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 0) == .inactive)
    }

    @Test func activeAndClickActiveMeanActive() {
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 1) == .active)
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 2) == .active)
    }

    @Test func onlyTheLowWordCounts() {
        // The high word carries the minimised flag; it must not change the state.
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 0x0001_0001) == .active)
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 0x0001_0000) == .inactive)
    }

    @Test func unknownValuesAreIgnored() {
        #expect(Win32ActivationRules.lifecycleState(forActivateWParam: 7) == nil)
    }
}
@Suite struct LiveResizeStateTests {
    private func size(_ width: Int, _ height: Int) -> SurfaceSize {
        SurfaceSize(width: width, height: height, scale: 1.5)
    }

    @Test func sizesOutsideADragAreDeliveredAtOnce() {
        var state = LiveResizeState()
        #expect(state.submit(size(800, 600)) == .deliverNow)
        #expect(!state.isLive)
    }

    @Test func theFirstSizeInADragSchedulesAFlush() {
        var state = LiveResizeState()
        state.beginLive()
        #expect(state.submit(size(800, 600)) == .scheduleFlush)
    }

    @Test func laterSizesBeforeTheFlushWait() {
        var state = LiveResizeState()
        state.beginLive()
        _ = state.submit(size(800, 600))
        #expect(state.submit(size(820, 600)) == .wait)
        #expect(state.submit(size(840, 600)) == .wait)
    }

    @Test func theFlushDeliversOnlyTheLatestSize() {
        var state = LiveResizeState()
        state.beginLive()
        _ = state.submit(size(800, 600))
        _ = state.submit(size(820, 600))
        _ = state.submit(size(840, 610))
        #expect(state.takeFlush() == size(840, 610))
        #expect(state.takeFlush() == nil)
    }

    @Test func afterAFlushANewSizeSchedulesAgain() {
        var state = LiveResizeState()
        state.beginLive()
        _ = state.submit(size(800, 600))
        _ = state.takeFlush()
        #expect(state.submit(size(900, 600)) == .scheduleFlush)
    }

    @Test func endingTheDragDeliversTheHeldSize() {
        var state = LiveResizeState()
        state.beginLive()
        _ = state.submit(size(800, 600))
        _ = state.submit(size(880, 640))
        #expect(state.endLive() == size(880, 640))
        #expect(!state.isLive)
    }

    @Test func endingWithNothingHeldDeliversNothing() {
        var state = LiveResizeState()
        state.beginLive()
        #expect(state.endLive() == nil)
    }

    @Test func aStaleFlushAfterTheDragDeliversNothing() {
        var state = LiveResizeState()
        state.beginLive()
        _ = state.submit(size(800, 600))
        _ = state.endLive()
        #expect(state.takeFlush() == nil)
    }
}
@Suite struct Win32DPIRulesTests {
    @Test func the100PercentDPIIsScaleOne() {
        #expect(Win32DPIRules.scale(forDPIChangedWParam: 96) == 1.0)
    }

    @Test func otherDPIsScaleFromNinetySix() {
        #expect(Win32DPIRules.scale(forDPIChangedWParam: 144) == 1.5)
        #expect(Win32DPIRules.scale(forDPIChangedWParam: 192) == 2.0)
    }

    @Test func onlyTheLowWordIsTheDPI() {
        // The high word repeats the Y DPI; the X DPI in the low word is the one used.
        #expect(Win32DPIRules.scale(forDPIChangedWParam: 0x00C0_0060) == 1.0)
    }

    @Test func aZeroDPIHasNoScale() {
        #expect(Win32DPIRules.scale(forDPIChangedWParam: 0) == nil)
    }
}
#endif
