import AdigaFoundation

/// Decides between a single tap and a double tap once a tap has won the arena (Flutter's DoubleTapGestureRecognizer
/// behaviour, on top of TapRecognizer).
///
/// With no `onDoubleTap`, a tap fires `onTap` at once. With one, the first tap waits `interval`: a second tap in that
/// time, close to the first, fires `onDoubleTap` and cancels the wait. Otherwise `onTap` fires when the wait ends.
///
/// The detector is shared by every press on one listener, so it keeps the first tap between presses.
@MainActor
public final class DoubleTapDetector {
    /// Called for a single tap.
    public var onTap: (@MainActor () -> Void)?
    /// Called for a double tap. Setting it makes single taps wait `interval`.
    public var onDoubleTap: (@MainActor () -> Void)?
    /// The longest gap between the two taps of a double tap.
    public var interval: Duration
    /// How far the second tap may land from the first, in logical points.
    public var slop: Double

    private let schedule: (@MainActor (Duration, @escaping @MainActor () -> Void) -> Void)?
    private var pendingPosition: Offset?
    /// Increases on each tap, so a wait from an earlier tap does nothing.
    private var generation = 0

    /// Creates a detector. `schedule` runs work after a delay; without it, a single tap waits forever.
    public init(
        interval: Duration = .milliseconds(300),
        slop: Double = 20,
        schedule: (@MainActor (Duration, @escaping @MainActor () -> Void) -> Void)?,
        onTap: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil
    ) {
        self.interval = interval
        self.slop = slop
        self.schedule = schedule
        self.onTap = onTap
        self.onDoubleTap = onDoubleTap
    }

    /// Called when a tap wins the arena at `position`.
    public func tapRecognised(at position: Offset) {
        guard onDoubleTap != nil else {
            onTap?()
            return
        }
        if let first = pendingPosition, distance(first, position) <= slop {
            pendingPosition = nil
            generation += 1
            onDoubleTap?()
            return
        }
        guard let schedule else {
            // Without a timer, the wait cannot end, so the single tap fires now.
            onTap?()
            return
        }
        pendingPosition = position
        generation += 1
        let current = generation
        schedule(interval) { [weak self] in
            self?.intervalElapsed(generation: current)
        }
    }

    private func intervalElapsed(generation: Int) {
        guard generation == self.generation, pendingPosition != nil else { return }
        pendingPosition = nil
        onTap?()
    }

    private func distance(_ a: Offset, _ b: Offset) -> Double {
        Swift.max(abs(a.dx - b.dx), abs(a.dy - b.dy))
    }
}
