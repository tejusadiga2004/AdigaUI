import AdigaFoundation
import AdigaPlatform
import Synchronization

/// Vsync seen by the frame scheduler. Each request is forwarded to the host's vsync, and the callback
/// is also kept here, so `AppRuntime.pumpFrame()` can run the pending frame without waiting for the host.
///
/// Only one callback is pending at a time. Whichever of the host's vsync and `fire(_:)` runs first takes
/// it; the other finds nothing and does nothing. A frame therefore runs once per request.
final class FrameVsync: VsyncSource, Sendable {
    private let forward: any VsyncSource
    private let pending = Mutex<(@Sendable (Duration) -> Void)?>(nil)

    init(forward: any VsyncSource) {
        self.forward = forward
    }

    func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        pending.withLock { $0 = callback }
        forward.requestCallback { [self] time in
            self.fire(time)
        }
    }

    /// Takes the pending callback, if any, and runs it with `time`.
    func fire(_ time: Duration) {
        let callback = pending.withLock { state -> (@Sendable (Duration) -> Void)? in
            let taken = state
            state = nil
            return taken
        }
        callback?(time)
    }
}

/// Run loop seen by the frame scheduler. Work posted while `runSynchronously` is active is queued and
/// run before it returns. Other work goes to the host's run loop.
final class FrameRunLoop: RunLoop, Sendable {
    private let forward: any RunLoop
    /// Non-nil only while `runSynchronously` is active. It holds the work posted so far.
    private let synchronousQueue = Mutex<[@Sendable () -> Void]?>(nil)

    init(forward: any RunLoop) {
        self.forward = forward
    }

    func post(_ work: @escaping @Sendable () -> Void) {
        let queued = synchronousQueue.withLock { state -> Bool in
            guard state != nil else { return false }
            state?.append(work)
            return true
        }
        if !queued {
            forward.post(work)
        }
    }

    func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        forward.postAfter(delay, work)
    }

    /// Runs `body`, then runs all work it posted, in order, before returning. Not re-entrant: a nested call would
    /// reset the queue of the outer call, so it is a programming error.
    func runSynchronously(_ body: () -> Void) {
        precondition(synchronousQueue.withLock { $0 == nil }, "runSynchronously is not re-entrant")
        synchronousQueue.withLock { $0 = [] }
        body()
        while let work = synchronousQueue.withLock({ state -> (@Sendable () -> Void)? in
            guard state?.isEmpty == false else { return nil }
            return state?.removeFirst()
        }) {
            work()
        }
        synchronousQueue.withLock { $0 = nil }
    }
}
