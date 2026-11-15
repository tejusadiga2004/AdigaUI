import AdigaFoundation
import AdigaPlatform

/// Timing for one frame. `vsyncTime` is the timestamp the platform passed to its vsync callback.
/// `workDuration` is the clock time spent running the frame's phases.
public struct FrameTiming: Hashable, Sendable {
    /// 1-based index of the frame since the scheduler was created.
    public var frameNumber: Int
    /// Vsync timestamp for this frame.
    public var vsyncTime: Duration
    /// Time between this vsync and the previous frame's vsync. `nil` for the first frame.
    public var interval: Duration?
    /// Clock time spent running the frame's phases. Zero while the frame is still running.
    public var workDuration: Duration

    /// Creates frame timing. Normally produced by `FrameScheduler`.
    public init(frameNumber: Int, vsyncTime: Duration, interval: Duration?, workDuration: Duration) {
        self.frameNumber = frameNumber
        self.vsyncTime = vsyncTime
        self.interval = interval
        self.workDuration = workDuration
    }
}

/// Runs one frame per vsync when work is pending (Design §6).
///
/// A frame runs four phases in order:
/// 1. begin-frame callbacks (persistent, every frame),
/// 2. transient callbacks (one-shot; the animation-ticker slot, empty in M1),
/// 3. persistent callbacks (build, layout, paint: every frame),
/// 4. post-frame callbacks (one-shot; callbacks added during this phase run next frame).
///
/// Frames are demand-driven. `scheduleFrame()` asks the vsync source for one callback, and repeated
/// requests before that callback fires share it. No request means no vsync callback and no frame.
///
/// Not yet: frame skipping under load, frame-budget reporting to tooling, and removal of persistent callbacks.
@MainActor
public final class FrameScheduler {
    /// A callback that runs during a frame phase.
    public typealias FrameCallback = @MainActor (FrameTiming) -> Void

    private let vsync: VsyncSource
    private let runLoop: RunLoop
    private let clock: Clock
    private var frameRequested = false
    private var frameNumber = 0
    private var lastVsyncTime: Duration?
    private var beginFrameCallbacks: [FrameCallback] = []
    private var transientCallbacks: [FrameCallback] = []
    private var persistentCallbacks: [FrameCallback] = []
    private var postFrameCallbacks: [FrameCallback] = []

    /// Timing of the most recently completed frame, or `nil` before the first frame.
    public private(set) var lastFrameTiming: FrameTiming?

    /// Whether a vsync callback is outstanding, so the next frame has been requested.
    public var hasScheduledFrame: Bool { frameRequested }

    /// Creates a scheduler.
    /// - Parameters:
    ///   - vsync: Source of per-display-refresh callbacks.
    ///   - runLoop: Where vsync callbacks are delivered to the main actor.
    ///   - clock: Measures how long each frame's phases take.
    public init(vsync: VsyncSource, runLoop: RunLoop, clock: Clock) {
        self.vsync = vsync
        self.runLoop = runLoop
        self.clock = clock
    }

    /// Requests a frame at the next vsync. Calls made before that vsync share one request.
    public func scheduleFrame() {
        guard !frameRequested else { return }
        frameRequested = true
        let loop = runLoop
        let scheduler = self
        vsync.requestCallback { time in
            loop.post {
                MainActor.assumeIsolated { scheduler.handleVsync(time) }
            }
        }
    }

    /// Adds a callback that runs in the begin-frame phase of every frame.
    public func addBeginFrameCallback(_ callback: @escaping FrameCallback) {
        beginFrameCallbacks.append(callback)
    }

    /// Adds a one-shot callback for the transient phase of the next frame, and requests that frame.
    public func addTransientFrameCallback(_ callback: @escaping FrameCallback) {
        transientCallbacks.append(callback)
        scheduleFrame()
    }

    /// Adds a callback that runs in the persistent phase (build, layout, paint) of every frame.
    public func addPersistentFrameCallback(_ callback: @escaping FrameCallback) {
        persistentCallbacks.append(callback)
    }

    /// Adds a one-shot callback that runs after the current frame's persistent phase. It does not request a frame.
    public func addPostFrameCallback(_ callback: @escaping FrameCallback) {
        postFrameCallbacks.append(callback)
    }

    private func handleVsync(_ time: Duration) {
        // Clear the flag first so that work scheduled during this frame requests the next vsync.
        frameRequested = false
        frameNumber += 1
        let interval = lastVsyncTime.map { time - $0 }
        lastVsyncTime = time
        let timing = FrameTiming(frameNumber: frameNumber, vsyncTime: time, interval: interval, workDuration: .zero)

        let start = clock.now()
        for callback in beginFrameCallbacks { callback(timing) }

        let transient = transientCallbacks
        transientCallbacks = []
        for callback in transient { callback(timing) }

        for callback in persistentCallbacks { callback(timing) }

        let postFrame = postFrameCallbacks
        postFrameCallbacks = []
        for callback in postFrame { callback(timing) }

        var finished = timing
        finished.workDuration = clock.now() - start
        lastFrameTiming = finished
    }
}
