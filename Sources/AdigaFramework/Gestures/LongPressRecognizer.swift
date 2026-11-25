import AdigaFoundation

/// Recognises a long press: a pointer held still for `delay` without moving more than `slop` points (Flutter's
/// LongPressGestureRecognizer, one pointer).
///
/// The win comes from a timer. `schedule` runs `work` on the UI thread after a delay, so the recogniser fires while the
/// pointer is still down. Without a `schedule`, the press cannot fire.
@MainActor
public final class LongPressRecognizer: GestureArenaMember {
    /// How long the pointer must stay down, in time.
    public var delay: Duration
    /// How far the pointer may move and still count as held still, in logical points.
    public var slop: Double
    /// Called once when the long press wins.
    public var onLongPress: (@MainActor () -> Void)?

    private let schedule: (@MainActor (Duration, @escaping @MainActor () -> Void) -> Void)?
    private var start: Offset?
    private var isRejected = false
    /// Increases on each pointer-down, so a timer from an earlier press does nothing.
    private var generation = 0
    private weak var arena: GestureArena?

    /// Creates a recogniser with a delay of 500 ms and a `slop` of 8 points.
    public init(
        delay: Duration = .milliseconds(500),
        slop: Double = 8,
        schedule: (@MainActor (Duration, @escaping @MainActor () -> Void) -> Void)?,
        onLongPress: (@MainActor () -> Void)? = nil
    ) {
        self.delay = delay
        self.slop = slop
        self.schedule = schedule
        self.onLongPress = onLongPress
    }

    /// Joins `arena`, records where the pointer went down, and starts the timer.
    public func pointerDown(at position: Offset, in arena: GestureArena) {
        self.arena = arena
        start = position
        isRejected = false
        generation += 1
        let current = generation
        arena.add(self)
        schedule?(delay) { [weak self] in
            self?.timerFired(generation: current)
        }
    }

    /// Gives up once the pointer has moved beyond `slop`.
    public func pointerMove(to position: Offset) {
        guard let start, !isRejected else { return }
        let distance = Swift.max(abs(position.dx - start.dx), abs(position.dy - start.dy))
        if distance > slop {
            arena?.reject(self)
        }
    }

    /// Ends the press. A press that has not won simply leaves the arena.
    public func pointerUp() {
        start = nil
    }

    private func timerFired(generation: Int) {
        guard generation == self.generation, start != nil, !isRejected, let arena else { return }
        if arena.accept(self) {
            onLongPress?()
        }
    }

    public func acceptGesture() {}

    public func rejectGesture() {
        isRejected = true
    }
}
