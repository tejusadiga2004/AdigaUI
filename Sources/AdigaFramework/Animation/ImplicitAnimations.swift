import AdigaFoundation

/// Moves a value toward a target, restarting from where it is whenever the target changes. Owned by the widget's
/// `@State`, so it survives rebuilds.
@MainActor
final class TweenDriver<Value: Lerpable & Equatable>: ChangeNotifier {
    private(set) var current: Value?
    private var controller: AnimationController?
    private var from: Value?
    private var target: Value?
    private var curve: Curve = .linear

    /// The value to show now.
    func value(for target: Value) -> Value { current ?? target }

    /// Follows `newTarget`. The first call shows it at once. A later change animates from the value on show.
    func update(
        target newTarget: Value, duration: Duration, curve newCurve: Curve, scheduler: (any TickerScheduler)?
    ) {
        curve = newCurve
        guard let shown = current else {
            current = newTarget
            target = newTarget
            return
        }
        guard newTarget != target else {
            controller?.duration = duration
            return
        }
        target = newTarget
        from = shown
        controller?.dispose()
        let next = AnimationController(scheduler: scheduler, duration: duration)
        controller = next
        next.addListener { [weak self, weak next] in
            guard let self, let next, let from = self.from, let target = self.target else { return }
            self.current = Value.lerp(from, target, self.curve.transform(next.value))
            self.notifyListeners()
        }
        next.forward()
    }

    override func dispose() {
        controller?.dispose()
        controller = nil
        super.dispose()
    }
}

/// Animates from the last `value` to a new one whenever it changes, and builds with the value in between (Flutter's
/// TweenAnimationBuilder). The first build shows `value` with no animation. With no ticker scope above, a change shows
/// the new value at once.
///
/// ```swift
/// TweenAnimationBuilder(value: expanded ? 200.0 : 100.0, duration: .milliseconds(300), curve: .easeInOut) { _, width in
///     SizedBox(width: width, height: 40)
/// }
/// ```
public struct TweenAnimationBuilder<Value: Lerpable & Equatable>: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The value to move toward.
    public var value: Value
    /// How long a change takes.
    public var duration: Duration
    /// How the change is eased.
    public var curve: Curve
    /// Builds the subtree for the value on show.
    public var builder: @MainActor (any BuildContext, Value) -> any Widget

    @State private var driver = TweenDriver<Value>()

    /// Creates a builder that animates toward `value`.
    public init(
        key: Key? = nil, value: Value, duration: Duration, curve: Curve = .linear,
        builder: @escaping @MainActor (any BuildContext, Value) -> any Widget
    ) {
        self.key = key
        self.value = value
        self.duration = duration
        self.curve = curve
        self.builder = builder
    }

    public func dispose(context: any BuildContext) {
        driver.dispose()
    }

    public func build(context: any BuildContext) -> any Widget {
        let driver = driver
        driver.update(target: value, duration: duration, curve: curve, scheduler: context.tickerScheduler)
        let builder = builder
        let target = value
        return ListenableBuilder(listenable: driver) { inner in
            builder(inner, driver.value(for: target))
        }
    }
}

/// An `Opacity` that fades to a new `opacity` over `duration` (Flutter's AnimatedOpacity).
public struct AnimatedOpacity: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The opacity to reach, from 0 to 1.
    public var opacity: Double
    /// How long a change takes.
    public var duration: Duration
    /// How the change is eased.
    public var curve: Curve
    /// The child.
    public var child: (any Widget)?

    /// Creates an animated opacity.
    public init(
        key: Key? = nil, opacity: Double, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil
    ) {
        self.key = key
        self.opacity = opacity
        self.duration = duration
        self.curve = curve
        self.child = child
    }

    public func build(context: any BuildContext) -> any Widget {
        let child = child
        return TweenAnimationBuilder(value: opacity, duration: duration, curve: curve) { _, value in
            Opacity(opacity: value, child: child)
        }
    }
}

/// A `Padding` that animates to new insets (Flutter's AnimatedPadding).
public struct AnimatedPadding: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The insets to reach.
    public var padding: EdgeInsets
    /// How long a change takes.
    public var duration: Duration
    /// How the change is eased.
    public var curve: Curve
    /// The child.
    public var child: (any Widget)?

    /// Creates an animated padding.
    public init(
        key: Key? = nil, padding: EdgeInsets, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil
    ) {
        self.key = key
        self.padding = padding
        self.duration = duration
        self.curve = curve
        self.child = child
    }

    public func build(context: any BuildContext) -> any Widget {
        let child = child
        return TweenAnimationBuilder(value: padding, duration: duration, curve: curve) { _, value in
            Padding(padding: value, child: child)
        }
    }
}

/// A box whose size and color animate to new values (Flutter's AnimatedContainer, for width, height, color and
/// padding). A nil `width`, `height` or `color` is not animated.
public struct AnimatedContainer: ComponentWidget {
    /// Identity among siblings.
    public var key: Key?
    /// The width to reach, or nil to let the child decide.
    public var width: Double?
    /// The height to reach, or nil to let the child decide.
    public var height: Double?
    /// The background color to reach, or nil for none.
    public var color: Color?
    /// The insets around the child.
    public var padding: EdgeInsets
    /// How long a change takes.
    public var duration: Duration
    /// How the change is eased.
    public var curve: Curve
    /// The child.
    public var child: (any Widget)?

    /// Creates an animated container.
    public init(
        key: Key? = nil, width: Double? = nil, height: Double? = nil, color: Color? = nil,
        padding: EdgeInsets = .zero, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil
    ) {
        self.key = key
        self.width = width
        self.height = height
        self.color = color
        self.padding = padding
        self.duration = duration
        self.curve = curve
        self.child = child
    }

    public func build(context: any BuildContext) -> any Widget {
        let child = child
        let width = width
        let height = height
        let color = color
        let padding = padding
        let duration = duration
        let curve = curve
        let target = AnimatedContainerValues(
            width: width ?? 0, height: height ?? 0, color: color ?? .transparent, padding: padding)
        return TweenAnimationBuilder(value: target, duration: duration, curve: curve) { _, value in
            var inner: (any Widget)? = child
            inner = Padding(padding: value.padding, child: inner)
            if color != nil {
                inner = ColoredBox(color: value.color, child: inner)
            }
            if width != nil || height != nil {
                inner = SizedBox(
                    width: width == nil ? nil : value.width, height: height == nil ? nil : value.height, child: inner)
            }
            return inner ?? SizedBox()
        }
    }
}

/// The animated fields of `AnimatedContainer`, blended together.
struct AnimatedContainerValues: Lerpable, Equatable {
    var width: Double
    var height: Double
    var color: Color
    var padding: EdgeInsets

    static func lerp(_ a: AnimatedContainerValues, _ b: AnimatedContainerValues, _ t: Double) -> AnimatedContainerValues {
        AnimatedContainerValues(
            width: .lerp(a.width, b.width, t), height: .lerp(a.height, b.height, t),
            color: .lerp(a.color, b.color, t), padding: .lerp(a.padding, b.padding, t))
    }
}
