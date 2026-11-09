import Synchronization

/// A monotonic time source. Injected so tests and the scheduler can control time.
public protocol Clock: Sendable {
    /// Time elapsed since the clock's origin.
    func now() -> Duration
}

/// Real monotonic time, measured from the moment the clock was created.
public struct SystemClock: Clock {
    private let origin: ContinuousClock.Instant

    public init() {
        origin = ContinuousClock.now
    }

    public func now() -> Duration {
        origin.duration(to: ContinuousClock.now)
    }
}

/// A clock that only moves when told to. Starts at zero.
public final class FakeClock: Clock {
    private let storage = Mutex<Duration>(.zero)

    public init() {}

    public func now() -> Duration {
        storage.withLock { $0 }
    }

    public func advance(by delta: Duration) {
        storage.withLock { $0 += delta }
    }
}
