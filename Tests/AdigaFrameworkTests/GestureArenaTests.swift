import AdigaFoundation
import Testing

@testable import AdigaFramework

/// A member that records whether the arena accepted or rejected it. Main actor only.
@MainActor
private final class ProbeMember: GestureArenaMember {
    private(set) var accepted = false
    private(set) var rejected = false

    func acceptGesture() { accepted = true }
    func rejectGesture() { rejected = true }
}

@Suite("Gesture arena (E13-S2-T1)")
@MainActor
struct GestureArenaTests {
    @Test func acceptingAMemberRejectsTheOthers() {
        let arena = GestureArena()
        let a = ProbeMember()
        let b = ProbeMember()
        arena.add(a)
        arena.add(b)
        #expect(arena.accept(a))
        #expect(a.accepted && !a.rejected)
        #expect(b.rejected && !b.accepted)
        #expect(arena.winner === a)
    }

    @Test func rejectingDownToOneMemberAcceptsIt() {
        let arena = GestureArena()
        let a = ProbeMember()
        let b = ProbeMember()
        arena.add(a)
        arena.add(b)
        arena.reject(a)
        #expect(a.rejected)
        #expect(b.accepted)
        #expect(arena.winner === b)
    }

    @Test func sweepGivesTheWinToTheOldestMember() {
        let arena = GestureArena()
        let a = ProbeMember()
        let b = ProbeMember()
        arena.add(a)
        arena.add(b)
        arena.sweep()
        #expect(a.accepted)
        #expect(b.rejected)
    }

    @Test func aDecidedArenaIgnoresLaterMembersAndDecisions() {
        let arena = GestureArena()
        let a = ProbeMember()
        let late = ProbeMember()
        arena.add(a)
        arena.accept(a)
        arena.add(late)
        #expect(!arena.accept(late))
        #expect(!late.accepted)
    }
}

@Suite("Tap and drag recognisers (E13-S2-T2, T5)")
@MainActor
struct RecognizerTests {
    @Test func aStillPointerTaps() {
        let arena = GestureArena()
        var taps = 0
        let tap = TapRecognizer(onTap: { taps += 1 })
        tap.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        tap.pointerMove(to: Offset(dx: 12, dy: 13))
        tap.pointerUp()
        #expect(taps == 1)
    }

    @Test func aPointerThatMovesTooFarIsNotATap() {
        let arena = GestureArena()
        var taps = 0
        let tap = TapRecognizer(onTap: { taps += 1 })
        tap.pointerDown(at: Offset(dx: 10, dy: 10), in: arena)
        tap.pointerMove(to: Offset(dx: 40, dy: 10))
        tap.pointerUp()
        #expect(taps == 0)
    }

    @Test func aVerticalDragReportsDeltasOnceItWins() {
        let arena = GestureArena()
        var deltas: [Double] = []
        var ended = false
        let drag = VerticalDragRecognizer(
            onUpdate: { deltas.append($0) },
            onEnd: { ended = true })
        drag.pointerDown(at: Offset(dx: 0, dy: 0), in: arena)
        drag.pointerMove(to: Offset(dx: 0, dy: 4))
        #expect(deltas.isEmpty)
        drag.pointerMove(to: Offset(dx: 0, dy: 20))
        // The first update carries the whole distance moved so far.
        #expect(deltas == [20])
        drag.pointerMove(to: Offset(dx: 0, dy: 25))
        #expect(deltas == [20, 5])
        drag.pointerUp()
        #expect(ended)
    }

    @Test func aHorizontalMovementDoesNotStartAVerticalDrag() {
        let arena = GestureArena()
        var deltas: [Double] = []
        let drag = VerticalDragRecognizer(onUpdate: { deltas.append($0) })
        drag.pointerDown(at: Offset(dx: 0, dy: 0), in: arena)
        drag.pointerMove(to: Offset(dx: 100, dy: 2))
        #expect(deltas.isEmpty)
    }

    @Test func aTapLosesToAVerticalDragInTheSameArena() {
        let arena = GestureArena()
        var taps = 0
        var deltas: [Double] = []
        let tap = TapRecognizer(onTap: { taps += 1 })
        let drag = VerticalDragRecognizer(onUpdate: { deltas.append($0) })
        tap.pointerDown(at: Offset(dx: 0, dy: 0), in: arena)
        drag.pointerDown(at: Offset(dx: 0, dy: 0), in: arena)
        drag.pointerMove(to: Offset(dx: 0, dy: 30))
        tap.pointerUp()
        drag.pointerUp()
        #expect(taps == 0)
        #expect(deltas == [30])
    }
}
