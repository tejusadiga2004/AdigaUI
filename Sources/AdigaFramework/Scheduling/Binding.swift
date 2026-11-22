import AdigaFoundation
import AdigaPlatform

/// Owns the frame scheduler for one window and is the entry point for requesting frames.
///
/// Repeated `scheduleFrame()` calls before the next vsync produce one frame.
///
/// Not yet: `runApp` and root attachment, and the Build/Pipeline wiring (E8-S2-T1..T3). These need the
/// Element and render trees, which land in later M1 tasks.
@MainActor
public final class AdigaBinding {
    /// The scheduler that runs this binding's frames.
    public let scheduler: FrameScheduler

    /// Creates a binding around an existing scheduler.
    public init(scheduler: FrameScheduler) {
        self.scheduler = scheduler
    }

    /// Creates a binding whose scheduler uses the vsync source and run loop of `host`.
    /// - Parameter clock: Measures frame work. Defaults to the system clock.
    public convenience init(host: PlatformHost, clock: Clock = SystemClock()) {
        self.init(scheduler: FrameScheduler(vsync: host.vsync, runLoop: host.runLoop, clock: clock))
    }

    /// Requests a frame at the next vsync. Repeated calls before that vsync share one frame.
    public func scheduleFrame() {
        scheduler.scheduleFrame()
    }

    /// Whether a frame is already waiting for the next vsync.
    public var hasScheduledFrame: Bool {
        scheduler.hasScheduledFrame
    }
}
