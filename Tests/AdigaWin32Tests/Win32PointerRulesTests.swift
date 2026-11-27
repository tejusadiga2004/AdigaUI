#if os(Windows)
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
#endif
