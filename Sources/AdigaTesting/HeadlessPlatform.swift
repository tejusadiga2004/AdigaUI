import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import Synchronization

/// Vsync that only fires when `tick()` is called, delivering the fake clock's current time.
public final class FakeVsync: VsyncSource, Sendable {
    private let callbacks = Mutex<[@Sendable (Duration) -> Void]>([])
    private let clock: Clock

    public init(clock: Clock) {
        self.clock = clock
    }

    public func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        callbacks.withLock { $0.append(callback) }
    }

    /// Delivers one frame to every callback requested so far. Returns how many ran.
    @discardableResult
    public func tick() -> Int {
        let pending = callbacks.withLock { s -> [@Sendable (Duration) -> Void] in
            let taken = s
            s = []
            return taken
        }
        let now = clock.now()
        for callback in pending { callback(now) }
        return pending.count
    }
}

/// Surface that keeps the last presented frame in memory.
public final class HeadlessSurface: RenderSurface, Sendable {
    public let descriptor: NativeSurfaceDescriptor
    private let lastFrame = Mutex<Framebuffer?>(nil)

    public init(width: Int, height: Int, scale: Double = 1) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height, scale: scale)
    }

    public func present(_ framebuffer: Framebuffer) {
        lastFrame.withLock { $0 = framebuffer }
    }

    public var presentedFrame: Framebuffer? { lastFrame.withLock { $0 } }
}

/// `PlatformHost` with no window: time is fake, vsync is manual, input is injected by tests.
@MainActor
public final class HeadlessPlatform: PlatformHost {
    public let clock: FakeClock
    public let fakeVsync: FakeVsync
    public let manualRunLoop: ManualRunLoop
    public let systemInfo: SystemInfo
    public let inputEvents: AsyncStream<PlatformEvent>
    private let continuation: AsyncStream<PlatformEvent>.Continuation

    public init(
        clock: FakeClock = FakeClock(),
        systemInfo: SystemInfo = SystemInfo(devicePixelRatio: 1, isDarkMode: false, locale: "en_US")
    ) {
        self.clock = clock
        self.fakeVsync = FakeVsync(clock: clock)
        self.manualRunLoop = ManualRunLoop()
        self.systemInfo = systemInfo
        let (stream, continuation) = AsyncStream.makeStream(of: PlatformEvent.self)
        self.inputEvents = stream
        self.continuation = continuation
    }

    public var vsync: VsyncSource { fakeVsync }
    public var runLoop: RunLoop { manualRunLoop }

    /// Queues an input event for consumers of `inputEvents`.
    public func inject(_ event: PlatformEvent) {
        continuation.yield(event)
    }

    /// Ends the input stream.
    public func finishInput() {
        continuation.finish()
    }
}
