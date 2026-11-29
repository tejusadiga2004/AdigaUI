import AdigaFoundation

/// Recognises a tap: a pointer that goes down and up without moving more than `slop` points (Flutter's
/// TapGestureRecognizer, one pointer).
@MainActor
public final class TapRecognizer: GestureArenaMember {
    /// How far the pointer may move and still count as a tap, in logical points.
    public var slop: Double
    /// Called once when the tap wins.
    public var onTap: (@MainActor () -> Void)?

    private var start: Offset?
    private var isRejected = false
    private weak var arena: GestureArena?

    /// Creates a recogniser with a `slop` of 8 points.
    public init(slop: Double = 8, onTap: (@MainActor () -> Void)? = nil) {
        self.slop = slop
        self.onTap = onTap
    }

    /// Joins `arena` and records where the pointer went down.
    public func pointerDown(at position: Offset, in arena: GestureArena) {
        self.arena = arena
        start = position
        isRejected = false
        arena.add(self)
    }

    /// Gives up once the pointer has moved beyond `slop`.
    public func pointerMove(to position: Offset) {
        guard let start, !isRejected else { return }
        let distance = Swift.max(abs(position.dx - start.dx), abs(position.dy - start.dy))
        if distance > slop {
            arena?.reject(self)
        }
    }

    /// Wins the arena if the pointer is still a tap at pointer-up.
    public func pointerUp() {
        guard let arena, start != nil, !isRejected else { return }
        if arena.accept(self) {
            onTap?()
        }
    }

    public func acceptGesture() {}

    public func rejectGesture() {
        isRejected = true
    }
}

/// Recognises a vertical drag: a pointer that moves more than `slop` points along y. Once it wins, every later
/// movement is reported as a delta (Flutter's VerticalDragGestureRecognizer, one pointer).
@MainActor
public final class VerticalDragRecognizer: GestureArenaMember {
    /// How far the pointer must move before the drag starts, in logical points.
    public var slop: Double
    /// Called with the movement along y, in logical points. The first call carries the whole distance moved so far.
    public var onUpdate: (@MainActor (Double) -> Void)?
    /// Called once when the drag ends (pointer-up after the drag won).
    public var onEnd: (@MainActor () -> Void)?

    private var start: Offset?
    private var last: Offset?
    private var isAccepted = false
    private var isRejected = false
    private weak var arena: GestureArena?

    /// Creates a recogniser with a `slop` of 8 points.
    public init(
        slop: Double = 8,
        onUpdate: (@MainActor (Double) -> Void)? = nil,
        onEnd: (@MainActor () -> Void)? = nil
    ) {
        self.slop = slop
        self.onUpdate = onUpdate
        self.onEnd = onEnd
    }

    /// Joins `arena` and records where the pointer went down.
    public func pointerDown(at position: Offset, in arena: GestureArena) {
        self.arena = arena
        start = position
        last = position
        isAccepted = false
        isRejected = false
        arena.add(self)
    }

    /// Starts the drag once the pointer has moved beyond `slop` along y; afterwards reports each movement.
    public func pointerMove(to position: Offset) {
        guard let start, let last, !isRejected else { return }
        self.last = position
        if isAccepted {
            onUpdate?(position.dy - last.dy)
            return
        }
        guard abs(position.dy - start.dy) > slop else { return }
        guard let arena, arena.accept(self) else { return }
        // `acceptGesture` has run, so the drag is live. Report the whole distance moved so far.
        onUpdate?(position.dy - start.dy)
    }

    /// Ends an accepted drag. A drag that never won simply leaves the arena.
    public func pointerUp() {
        if isAccepted {
            onEnd?()
        }
        start = nil
        last = nil
    }

    public func acceptGesture() {
        isAccepted = true
    }

    public func rejectGesture() {
        isRejected = true
    }
}

/// Recognises a horizontal drag: a pointer that moves more than `slop` points along x. Once it wins, every later
/// movement is reported as a delta (the horizontal counterpart of `VerticalDragRecognizer`, one pointer).
@MainActor
public final class HorizontalDragRecognizer: GestureArenaMember {
    /// How far the pointer must move before the drag starts, in logical points.
    public var slop: Double
    /// Called with the movement along x, in logical points. The first call carries the whole distance moved so far.
    public var onUpdate: (@MainActor (Double) -> Void)?
    /// Called once when the drag ends (pointer-up after the drag won).
    public var onEnd: (@MainActor () -> Void)?

    private var start: Offset?
    private var last: Offset?
    private var isAccepted = false
    private var isRejected = false
    private weak var arena: GestureArena?

    /// Creates a recogniser with a `slop` of 8 points.
    public init(
        slop: Double = 8,
        onUpdate: (@MainActor (Double) -> Void)? = nil,
        onEnd: (@MainActor () -> Void)? = nil
    ) {
        self.slop = slop
        self.onUpdate = onUpdate
        self.onEnd = onEnd
    }

    /// Joins `arena` and records where the pointer went down.
    public func pointerDown(at position: Offset, in arena: GestureArena) {
        self.arena = arena
        start = position
        last = position
        isAccepted = false
        isRejected = false
        arena.add(self)
    }

    /// Starts the drag once the pointer has moved beyond `slop` along x; afterwards reports each movement.
    public func pointerMove(to position: Offset) {
        guard let start, let last, !isRejected else { return }
        self.last = position
        if isAccepted {
            onUpdate?(position.dx - last.dx)
            return
        }
        guard abs(position.dx - start.dx) > slop else { return }
        guard let arena, arena.accept(self) else { return }
        onUpdate?(position.dx - start.dx)
    }

    /// Ends an accepted drag. A drag that never won simply leaves the arena.
    public func pointerUp() {
        if isAccepted {
            onEnd?()
        }
        start = nil
        last = nil
    }

    public func acceptGesture() {
        isAccepted = true
    }

    public func rejectGesture() {
        isRejected = true
    }
}
