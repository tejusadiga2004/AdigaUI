import Synchronization

/// The platform event loop. Embedders implement it on top of the native run loop
/// (NSRunLoop / CFRunLoop on macOS, the Win32 message pump on Windows, GLib main context on Linux).
public protocol RunLoop: Sendable {
    /// Runs `work` on the UI thread as soon as possible.
    func post(_ work: @escaping @Sendable () -> Void)

    /// Runs `work` on the UI thread once `delay` has elapsed.
    func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void)
}

/// Scheduling facade over a `RunLoop` and a `Clock`.
public final class TaskScheduler: Sendable {
    public let runLoop: RunLoop
    public let clock: Clock

    public init(runLoop: RunLoop, clock: Clock) {
        self.runLoop = runLoop
        self.clock = clock
    }

    public func post(_ work: @escaping @Sendable () -> Void) {
        runLoop.post(work)
    }

    public func schedule(after delay: Duration, _ work: @escaping @Sendable () -> Void) {
        runLoop.postAfter(delay, work)
    }
}

/// A run loop driven by hand, for tests and headless hosts.
/// Delayed work runs when `advance(by:)` moves the loop's time past its due time.
/// Work with the same due time runs in the order it was scheduled.
public final class ManualRunLoop: RunLoop {
    private struct Timer {
        let due: Duration
        let sequence: Int
        let work: @Sendable () -> Void
    }

    private struct State {
        var now: Duration = .zero
        var ready: [@Sendable () -> Void] = []
        var timers: [Timer] = []
        var sequence = 0
    }

    private let state = Mutex<State>(State())

    public init() {}

    public var now: Duration { state.withLock { $0.now } }

    public var pendingCount: Int { state.withLock { $0.ready.count + $0.timers.count } }

    public func post(_ work: @escaping @Sendable () -> Void) {
        state.withLock { $0.ready.append(work) }
    }

    public func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        state.withLock { s in
            s.timers.append(Timer(due: s.now + delay, sequence: s.sequence, work: work))
            s.sequence += 1
        }
    }

    /// Moves time forward and runs everything that becomes ready, in order. Returns the number of tasks run.
    @discardableResult
    public func advance(by delta: Duration) -> Int {
        state.withLock { $0.now += delta }
        var ran = 0
        while let work = nextReady() {
            work()
            ran += 1
        }
        return ran
    }

    private func nextReady() -> (@Sendable () -> Void)? {
        state.withLock { s -> (@Sendable () -> Void)? in
            if !s.ready.isEmpty { return s.ready.removeFirst() }
            let due = s.timers.indices.filter { s.timers[$0].due <= s.now }
            guard let index = due.min(by: { a, b in
                (s.timers[a].due, s.timers[a].sequence) < (s.timers[b].due, s.timers[b].sequence)
            }) else { return nil }
            return s.timers.remove(at: index).work
        }
    }
}
