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
#endif
