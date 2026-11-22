import Synchronization

/// Decides which thread the raster queue's jobs run on. Embedders implement it over their own thread
/// or GPU queue. The queue calls `execute` only when no drain is running, so jobs never overlap.
public protocol RasterExecutor: Sendable {
    /// Runs `job` on an executor thread, off the UI thread.
    func execute(_ job: @escaping @Sendable () -> Void)
}

/// Completion handle for work submitted to a `RasterThread`. Poll it from any thread.
public final class RasterTask<Value: Sendable>: Sendable {
    private struct State {
        var done = false
        var value: Value?
    }

    private let state = Mutex<State>(State())

    init() {}

    /// Whether the work has run to completion.
    public var isComplete: Bool {
        state.withLock { $0.done }
    }

    /// The work's result, or `nil` while it has not yet run.
    public var result: Value? {
        state.withLock { $0.value }
    }

    func complete(_ value: Value) {
        state.withLock { s in
            s.value = value
            s.done = true
        }
    }
}

/// A serial work queue for raster jobs (Design §6). Jobs run one at a time, in submission order, on the
/// executor. The UI thread submits work and polls the returned `RasterTask`.
///
/// Not yet: a bounded queue of depth 2 with back-pressure (E8-S3-T1), `Scene` handoff (E8-S3-T2), and
/// frame timing collection (E8-S3-T3).
public final class RasterThread: Sendable {
    private struct State {
        var pending: [@Sendable () -> Void] = []
        var draining = false
    }

    private let state = Mutex<State>(State())
    private let executor: RasterExecutor

    /// Creates a raster queue that runs its jobs on `executor`.
    public init(executor: RasterExecutor) {
        self.executor = executor
    }

    /// Number of jobs submitted but not yet started.
    public var pendingCount: Int {
        state.withLock { $0.pending.count }
    }

    /// Queues `work` to run on the raster thread and returns a handle to its result.
    @discardableResult
    public func submit<Value: Sendable>(_ work: @escaping @Sendable () -> Value) -> RasterTask<Value> {
        let task = RasterTask<Value>()
        enqueue { task.complete(work()) }
        return task
    }

    private func enqueue(_ job: @escaping @Sendable () -> Void) {
        let startDrain = state.withLock { s -> Bool in
            s.pending.append(job)
            if s.draining { return false }
            s.draining = true
            return true
        }
        if startDrain {
            executor.execute { [self] in drain() }
        }
    }

    private func drain() {
        while true {
            let next: (@Sendable () -> Void)? = state.withLock { s in
                if s.pending.isEmpty {
                    s.draining = false
                    return nil
                }
                return s.pending.removeFirst()
            }
            guard let job = next else { return }
            job()
        }
    }
}

/// Executor that holds jobs until the caller runs them, on the calling thread. Used by tests and headless hosts.
public final class ManualRasterExecutor: RasterExecutor {
    private let jobs = Mutex<[@Sendable () -> Void]>([])

    /// Creates an executor with no queued jobs.
    public init() {}

    /// Number of executor jobs waiting to run.
    public var pendingJobCount: Int {
        jobs.withLock { $0.count }
    }

    /// Stores `job` until `runPending()` is called.
    public func execute(_ job: @escaping @Sendable () -> Void) {
        jobs.withLock { $0.append(job) }
    }

    /// Runs waiting jobs in order on the calling thread, including jobs queued while running. Returns how many ran.
    @discardableResult
    public func runPending() -> Int {
        var ran = 0
        while true {
            let next: (@Sendable () -> Void)? = jobs.withLock { list in
                list.isEmpty ? nil : list.removeFirst()
            }
            guard let job = next else { return ran }
            job()
            ran += 1
        }
    }
}
