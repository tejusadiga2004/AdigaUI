import Synchronization

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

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

#if canImport(Darwin) || canImport(Glibc)
/// Boxes a job so it can cross the pthread boundary.
private final class RasterJobBox: Sendable {
    let job: @Sendable () -> Void

    init(job: @escaping @Sendable () -> Void) {
        self.job = job
    }
}

/// Runs each drain on a detached POSIX thread, so raster work stays off the UI thread.
/// `RasterThread` guarantees one drain at a time, so the jobs still run serially.
///
/// Not yet: thread reuse (a new thread starts for each drain) and Windows support.
public struct ThreadRasterExecutor: RasterExecutor {
    /// Creates a thread-backed executor.
    public init() {}

    /// Starts a detached thread that runs `job`.
    public func execute(_ job: @escaping @Sendable () -> Void) {
        let box = Unmanaged.passRetained(RasterJobBox(job: job)).toOpaque()
        #if canImport(Glibc)
        var thread: pthread_t = 0
        let started = pthread_create(
            &thread, nil,
            { arg in
                rasterThreadEntry(arg!)
                return nil
            }, box)
        #else
        var thread: pthread_t? = nil
        let started = pthread_create(
            &thread, nil,
            { arg in
                rasterThreadEntry(arg)
                return nil
            }, box)
        #endif
        if started != 0 {
            Unmanaged<RasterJobBox>.fromOpaque(box).release()
            // Without a thread the queue cannot drain, so the failure is fatal.
            fatalError("ThreadRasterExecutor: pthread_create failed with \(started)")
        }
        #if canImport(Glibc)
        pthread_detach(thread)
        #else
        pthread_detach(thread!)  // pthread_create succeeded, so the handle was written
        #endif
    }
}

private func rasterThreadEntry(_ arg: UnsafeMutableRawPointer) {
    let box = Unmanaged<RasterJobBox>.fromOpaque(arg).takeRetainedValue()
    box.job()
}
#endif
