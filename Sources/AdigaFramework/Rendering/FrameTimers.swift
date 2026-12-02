/// Timers for render objects, supplied by the runtime through `PipelineOwner.timers`. A render object uses them to
/// animate, such as the scrollbar's fade and the caret's blink. `after` runs `work` on the UI thread once `delay` has
/// passed, and each run that changes something asks for a frame, as any paint change does. `now` is the time since the
/// clock's origin. With no timers (a tree that no runtime drives), render objects simply do not animate.
public struct FrameTimers: Sendable {
    /// Runs `work` on the UI thread after `delay`.
    public let after: @Sendable (Duration, @escaping @Sendable () -> Void) -> Void
    /// The time since the clock's origin.
    public let now: @Sendable () -> Duration

    /// Creates timers from a delay function and a clock.
    public init(
        after: @escaping @Sendable (Duration, @escaping @Sendable () -> Void) -> Void,
        now: @escaping @Sendable () -> Duration
    ) {
        self.after = after
        self.now = now
    }
}

/// Converts a `Duration` to seconds, for the animation arithmetic that render objects do.
func seconds(_ duration: Duration) -> Double {
    let parts = duration.components
    return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
}

/// A weak reference that a `@Sendable` timer closure may capture. Timers run on the UI thread, where the render object
/// is used, so the reference is only read there.
final class WeakRender<T: AnyObject>: @unchecked Sendable {
    weak var value: T?

    init(_ value: T) {
        self.value = value
    }
}
