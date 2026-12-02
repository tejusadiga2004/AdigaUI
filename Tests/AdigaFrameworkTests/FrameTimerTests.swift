import AdigaFoundation
import AdigaGraphics
import Testing

@testable import AdigaFramework

/// A timer queue that runs by hand: `advance(to:)` moves the clock and runs the work that is due, in order.
private final class FakeTimerQueue: @unchecked Sendable {
    var now: Duration = .zero
    private var pending: [(due: Duration, work: @Sendable () -> Void)] = []

    var pendingCount: Int { pending.count }

    func timers() -> FrameTimers {
        FrameTimers(
            after: { delay, work in self.pending.append((self.now + delay, work)) },
            now: { self.now })
    }

    func advance(to target: Duration) {
        while let index = pending.indices.filter({ pending[$0].due <= target }).min(by: { pending[$0].due < pending[$1].due }) {
            let item = pending.remove(at: index)
            now = item.due
            item.work()
        }
        now = target
    }
}

/// Render objects that animate with the owner's timers: the scrollbar fade (P5-2) and the caret blink (P4-4).
@MainActor
@Suite("Frame timers (P5-2, P4-4)")
struct FrameTimerTests {
    private func seconds(_ value: Double) -> Duration {
        .milliseconds(Int(value * 1000))
    }

    @Test func theFadeHoldsThenFallsToNothing() {
        #expect(ScrollbarFade.opacity(idleSeconds: 0.3) == 1)
        #expect(abs(ScrollbarFade.opacity(idleSeconds: 0.75) - 0.5) < 0.0001)
        #expect(ScrollbarFade.opacity(idleSeconds: 2) == 0)
    }

    @Test func aScrollbarFadesAfterTheContentStops() {
        let queue = FakeTimerQueue()
        let owner = PipelineOwner()
        owner.timers = queue.timers()
        let controller = ScrollController()
        let bar = RenderScrollbar(controller: controller)
        owner.setRootNode(bar)
        owner.setRootConstraints(BoxConstraints.tight(Size(width: 8, height: 50)))
        owner.flushLayout()

        controller.position.setPixels(10)
        queue.advance(to: seconds(0.75))
        #expect(abs(bar.fadeOpacity - 0.5) < 0.1)

        queue.advance(to: seconds(1.2))
        #expect(bar.fadeOpacity == 0)
        #expect(queue.pendingCount == 0)
        _ = owner
    }

    @Test func movingAgainKeepsTheScrollbarVisible() {
        let queue = FakeTimerQueue()
        let owner = PipelineOwner()
        owner.timers = queue.timers()
        let controller = ScrollController()
        let bar = RenderScrollbar(controller: controller)
        owner.setRootNode(bar)
        owner.setRootConstraints(BoxConstraints.tight(Size(width: 8, height: 50)))
        owner.flushLayout()

        controller.position.setPixels(10)
        queue.advance(to: seconds(0.5))
        controller.position.setPixels(20)
        queue.advance(to: seconds(1.0))
        #expect(bar.fadeOpacity == 1)
        _ = owner
    }

    @Test func aScrollbarWithoutTimersStaysVisible() {
        let owner = PipelineOwner()
        let controller = ScrollController()
        let bar = RenderScrollbar(controller: controller)
        owner.setRootNode(bar)
        owner.setRootConstraints(BoxConstraints.tight(Size(width: 8, height: 50)))
        owner.flushLayout()

        controller.position.setPixels(10)
        #expect(bar.fadeOpacity == 1)
        _ = owner
    }

    @Test func aFocusedFieldBlinksItsCaret() {
        let queue = FakeTimerQueue()
        let owner = PipelineOwner()
        owner.timers = queue.timers()
        let field = RenderEditable(
            value: TextEditingValue(text: "ab", caret: 1), style: TextStyle(fontSize: 14), focused: true)
        owner.setRootNode(field)
        owner.setRootConstraints(BoxConstraints(maxWidth: 200, maxHeight: 30))
        owner.flushLayout()

        #expect(field.caretVisible)
        queue.advance(to: seconds(0.5))
        #expect(!field.caretVisible)
        queue.advance(to: seconds(1.0))
        #expect(field.caretVisible)
        _ = owner
    }

    @Test func aFieldThatLosesFocusStopsBlinking() {
        let queue = FakeTimerQueue()
        let owner = PipelineOwner()
        owner.timers = queue.timers()
        let field = RenderEditable(
            value: TextEditingValue(text: "ab", caret: 1), style: TextStyle(fontSize: 14), focused: true)
        owner.setRootNode(field)
        owner.setRootConstraints(BoxConstraints(maxWidth: 200, maxHeight: 30))
        owner.flushLayout()

        field.focused = false
        queue.advance(to: seconds(2))
        #expect(queue.pendingCount == 0)
        #expect(field.caretVisible)
        _ = owner
    }
}
