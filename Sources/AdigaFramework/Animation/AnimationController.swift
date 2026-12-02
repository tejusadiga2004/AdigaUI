import AdigaFoundation

/// Something that calls back once per frame, with the frame's time. The runtime provides one through `TickerScope`.
/// Each request is one-shot: ask again from the callback to keep going.
@MainActor
public protocol TickerScheduler: AnyObject {
    /// Runs `callback` in the next frame, with that frame's vsync time, and asks for the frame.
    func scheduleTick(_ callback: @escaping @MainActor (Duration) -> Void)
}

/// The state of an `AnimationController`.
public enum AnimationStatus: Hashable, Sendable {
    /// At the lower bound, not moving.
    case dismissed
    /// Moving toward the upper bound.
    case forward
    /// Moving toward the lower bound.
    case reverse
    /// At the upper bound, not moving.
    case completed
}

/// A value that runs from `lowerBound` to `upperBound` over `duration`, one step per frame (Flutter's
/// AnimationController). It is a `ChangeNotifier`: listeners are called on every step, so
/// `ListenableBuilder(listenable: controller)` rebuilds as it runs.
///
/// Make one where it can live as long as the widget that uses it, for example in `initState`, and call `dispose()` when
/// that widget goes away. Get the scheduler from `context.tickerScheduler`. With no scheduler (a tree that no runtime
/// drives), every move jumps straight to its target.
@MainActor
public final class AnimationController: ChangeNotifier {
    /// The value at the start. Usually 0.
    public let lowerBound: Double
    /// The value at the end. Usually 1.
    public let upperBound: Double
    /// How long a move across the whole range takes.
    public var duration: Duration
    /// Called when `status` changes.
    public var onStatusChanged: (@MainActor (AnimationStatus) -> Void)?

    /// The current value, between `lowerBound` and `upperBound`.
    public private(set) var value: Double
    /// Whether the controller is moving or where it stopped.
    public private(set) var status: AnimationStatus {
        didSet {
            if oldValue != status {
                onStatusChanged?(status)
            }
        }
    }

    /// `true` while a move is in progress.
    public var isAnimating: Bool { status == .forward || status == .reverse }

    private weak var scheduler: (any TickerScheduler)?
    private var generation = 0
    private var segment: Segment?
    private var repeatReversing: Bool?

    private struct Segment {
        let from: Double
        let to: Double
        let duration: Duration
        let curve: Curve
        var startTime: Duration?
    }

    /// Creates a controller at `initialValue` (default `lowerBound`).
    public init(
        scheduler: (any TickerScheduler)?, duration: Duration, lowerBound: Double = 0, upperBound: Double = 1,
        initialValue: Double? = nil
    ) {
        precondition(lowerBound <= upperBound, "lowerBound must not exceed upperBound")
        self.scheduler = scheduler
        self.duration = duration
        self.lowerBound = lowerBound
        self.upperBound = upperBound
        let start = Swift.min(Swift.max(initialValue ?? lowerBound, lowerBound), upperBound)
        self.value = start
        self.status = start == upperBound && lowerBound != upperBound ? .completed : .dismissed
        super.init()
    }

    /// Runs toward `upperBound`, from `from` when given.
    public func forward(from: Double? = nil) {
        if let from { setValue(from) }
        animate(to: upperBound, duration: remainingDuration(to: upperBound), curve: .linear)
    }

    /// Runs toward `lowerBound`, from `from` when given.
    public func reverse(from: Double? = nil) {
        if let from { setValue(from) }
        animate(to: lowerBound, duration: remainingDuration(to: lowerBound), curve: .linear)
    }

    /// Runs to `target` over `duration` (default: the share of `duration` that the distance covers), shaped by `curve`.
    public func animate(to target: Double, duration: Duration? = nil, curve: Curve = .linear) {
        let goal = Swift.min(Swift.max(target, lowerBound), upperBound)
        repeatReversing = nil
        start(to: goal, duration: duration ?? remainingDuration(to: goal), curve: curve)
    }

    /// Runs back and forth, or from the start again each time when `reverse` is false, until `stop()`.
    public func `repeat`(reverse: Bool = false) {
        repeatReversing = reverse
        start(to: upperBound, duration: remainingDuration(to: upperBound), curve: .linear)
    }

    /// Stops where it is. The status becomes `completed` or `dismissed` only at the bounds; elsewhere it keeps the
    /// last direction until the next move.
    public func stop() {
        generation += 1
        segment = nil
        repeatReversing = nil
        if value == upperBound {
            status = .completed
        } else if value == lowerBound {
            status = .dismissed
        }
    }

    /// Stops and returns to `lowerBound`.
    public func reset() {
        stop()
        setValue(lowerBound)
        status = .dismissed
    }

    /// Stops and drops all listeners. Do not use it afterwards.
    public override func dispose() {
        generation += 1
        segment = nil
        repeatReversing = nil
        scheduler = nil
        super.dispose()
    }

    private func remainingDuration(to target: Double) -> Duration {
        let range = upperBound - lowerBound
        guard range > 0 else { return .zero }
        return duration * (Swift.abs(target - value) / range)
    }

    private func setValue(_ newValue: Double) {
        let clamped = Swift.min(Swift.max(newValue, lowerBound), upperBound)
        if clamped != value {
            value = clamped
            notifyListeners()
        }
    }

    private func start(to target: Double, duration: Duration, curve: Curve) {
        generation += 1
        let direction: AnimationStatus = target >= value ? .forward : .reverse
        guard duration > .zero, scheduler != nil, target != value else {
            segment = nil
            setValue(target)
            status = target == upperBound ? .completed : (target == lowerBound ? .dismissed : direction)
            return
        }
        status = direction
        segment = Segment(from: value, to: target, duration: duration, curve: curve, startTime: nil)
        requestTick()
    }

    private func requestTick() {
        let token = generation
        scheduler?.scheduleTick { [weak self] time in
            guard let self, self.generation == token else { return }
            self.tick(time)
        }
    }

    private func tick(_ time: Duration) {
        guard var current = segment else { return }
        let begin = current.startTime ?? time
        current.startTime = begin
        segment = current
        let elapsed = seconds(time - begin)
        let total = seconds(current.duration)
        let progress = total > 0 ? Swift.min(elapsed / total, 1) : 1
        setValue(Double.lerp(current.from, current.to, current.curve.transform(progress)))
        guard progress >= 1 else {
            requestTick()
            return
        }
        segment = nil
        if let reversing = repeatReversing {
            // Back and forth turns around at each end. Otherwise it jumps back to the start and runs again.
            let goesUp = current.to == lowerBound
            if !reversing { setValue(lowerBound) }
            let next = reversing ? (goesUp ? upperBound : lowerBound) : upperBound
            start(to: next, duration: duration, curve: .linear)
            repeatReversing = reversing
            return
        }
        status = current.to == upperBound ? .completed : (current.to == lowerBound ? .dismissed : status)
    }
}

/// Gives a subtree the `TickerScheduler` that drives its animations. `runApp` puts one above the app. Read it with
/// `context.tickerScheduler`.
public struct TickerScope: InheritedWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The scheduler.
    public var scheduler: any TickerScheduler
    /// The subtree.
    public var child: (any Widget)?

    /// Creates a ticker scope.
    public init(key: Key? = nil, scheduler: any TickerScheduler, child: (any Widget)? = nil) {
        self.key = key
        self.scheduler = scheduler
        self.child = child
    }

    /// The scheduler of a runtime does not change, so dependents are not rebuilt.
    public func updateShouldNotify(_ oldWidget: any InheritedWidget) -> Bool {
        (oldWidget as? TickerScope).map { $0.scheduler !== scheduler } ?? true
    }
}

@MainActor
extension BuildContext {
    /// The nearest `TickerScheduler` above this context, or nil when no runtime drives the tree.
    public var tickerScheduler: (any TickerScheduler)? {
        dependOnInheritedWidget(of: TickerScope.self)?.scheduler
    }
}
