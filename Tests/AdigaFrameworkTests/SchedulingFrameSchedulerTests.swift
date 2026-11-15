import AdigaFoundation
import AdigaPlatform
import Synchronization
import Testing

@testable import AdigaFramework

/// Vsync source that holds callbacks until the test fires them.
final class SchedulingFakeVsync: VsyncSource {
    private struct State {
        var callbacks: [@Sendable (Duration) -> Void] = []
        var requests = 0
    }

    private let state = Mutex<State>(State())

    init() {}

    var requestCount: Int { state.withLock { $0.requests } }

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        state.withLock { s in
            s.callbacks.append(callback)
            s.requests += 1
        }
    }

    /// Fires and clears the outstanding callbacks with `time`.
    func fire(at time: Duration) {
        let callbacks = state.withLock { s -> [@Sendable (Duration) -> Void] in
            let all = s.callbacks
            s.callbacks = []
            return all
        }
        for callback in callbacks { callback(time) }
    }
}

/// Runs one frame: fires the vsync at `time`, then drains the run loop so the posted frame work runs.
@MainActor
private func runFrame(at time: Duration, vsync: SchedulingFakeVsync, loop: ManualRunLoop) {
    vsync.fire(at: time)
    loop.advance(by: .zero)
}

@MainActor
private func makeScheduler() -> (FrameScheduler, SchedulingFakeVsync, ManualRunLoop, FakeClock) {
    let vsync = SchedulingFakeVsync()
    let loop = ManualRunLoop()
    let clock = FakeClock()
    let scheduler = FrameScheduler(vsync: vsync, runLoop: loop, clock: clock)
    return (scheduler, vsync, loop, clock)
}

@Suite @MainActor struct SchedulingFrameSchedulerTests {
    @Test func idleSchedulerRequestsNoVsync() {
        let (_, vsync, _, _) = makeScheduler()
        #expect(vsync.requestCount == 0)
    }

    @Test func frameIsRequestedOnceEvenWhenScheduledManyTimes() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        let binding = AdigaBinding(scheduler: scheduler)
        var frames = 0
        scheduler.addPersistentFrameCallback { _ in frames += 1 }

        for _ in 0..<5 { binding.scheduleFrame() }
        #expect(vsync.requestCount == 1)
        #expect(binding.hasScheduledFrame)

        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        #expect(frames == 1)
        #expect(!binding.hasScheduledFrame)
    }

    @Test func workScheduledDuringFrameRequestsTheNextVsync() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        var frames = 0
        scheduler.addPersistentFrameCallback { _ in
            frames += 1
            if frames == 1 { scheduler.scheduleFrame() }
        }

        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        #expect(frames == 1)
        #expect(vsync.requestCount == 2)

        runFrame(at: .milliseconds(32), vsync: vsync, loop: loop)
        #expect(frames == 2)
        #expect(vsync.requestCount == 2)
    }

    @Test func callbacksRunInPhaseOrder() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        var order: [String] = []
        scheduler.addPostFrameCallback { _ in order.append("post") }
        scheduler.addPersistentFrameCallback { _ in order.append("persistent") }
        scheduler.addTransientFrameCallback { _ in order.append("transient") }
        scheduler.addBeginFrameCallback { _ in order.append("begin") }

        // Adding a transient callback requests a frame, so one vsync runs all four phases.
        #expect(vsync.requestCount == 1)
        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        #expect(order == ["begin", "transient", "persistent", "post"])
    }

    @Test func noFrameRunsWithoutARequest() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        var ran = 0
        scheduler.addPersistentFrameCallback { _ in ran += 1 }
        scheduler.addBeginFrameCallback { _ in ran += 1 }
        scheduler.addPostFrameCallback { _ in ran += 1 }
        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        #expect(ran == 0)
        #expect(vsync.requestCount == 0)
    }

    @Test func transientAndPostFrameCallbacksAreOneShot() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        var transient = 0
        var post = 0
        scheduler.addTransientFrameCallback { _ in transient += 1 }
        scheduler.addPostFrameCallback { _ in post += 1 }

        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(32), vsync: vsync, loop: loop)
        #expect(transient == 1)
        #expect(post == 1)
    }

    @Test func postFrameCallbacksAddedDuringAFrameRunInThatFrameOrTheNext() {
        let (scheduler, vsync, loop, _) = makeScheduler()
        var runs: [Int] = []
        scheduler.addPersistentFrameCallback { timing in
            if timing.frameNumber == 1 {
                scheduler.addPostFrameCallback { t in
                    runs.append(t.frameNumber)
                    // Added during the post phase: must wait for the next frame.
                    scheduler.addPostFrameCallback { t2 in runs.append(t2.frameNumber * 100) }
                }
            }
        }
        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(16), vsync: vsync, loop: loop)
        #expect(runs == [1])

        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(32), vsync: vsync, loop: loop)
        #expect(runs == [1, 200])
    }

    @Test func frameTimeComesFromVsyncAndWorkTimeFromClock() {
        let (scheduler, vsync, loop, clock) = makeScheduler()
        var seen: [FrameTiming] = []
        scheduler.addPersistentFrameCallback { timing in
            seen.append(timing)
            clock.advance(by: .milliseconds(4))
        }

        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(100), vsync: vsync, loop: loop)
        #expect(seen.count == 1)
        #expect(seen[0].frameNumber == 1)
        #expect(seen[0].vsyncTime == .milliseconds(100))
        #expect(seen[0].interval == nil)

        scheduler.scheduleFrame()
        runFrame(at: .milliseconds(116), vsync: vsync, loop: loop)
        #expect(seen[1].frameNumber == 2)
        #expect(seen[1].vsyncTime == .milliseconds(116))
        #expect(seen[1].interval == .milliseconds(16))

        let last = scheduler.lastFrameTiming
        #expect(last?.frameNumber == 2)
        #expect(last?.vsyncTime == .milliseconds(116))
        #expect(last?.workDuration == .milliseconds(4))
    }

    @Test func bindingFromHostUsesSchedulerOnSameVsync() {
        let vsync = SchedulingFakeVsync()
        let loop = ManualRunLoop()
        let scheduler = FrameScheduler(vsync: vsync, runLoop: loop, clock: FakeClock())
        let binding = AdigaBinding(scheduler: scheduler)
        #expect(binding.scheduler === scheduler)
        binding.scheduleFrame()
        #expect(vsync.requestCount == 1)
    }
}
