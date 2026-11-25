import AdigaFoundation
import AdigaPlatform

/// Reports pointer events that land on it or its child (Flutter's RenderPointerListener).
///
/// It is opaque: it is hit anywhere inside its bounds, even over empty space, and it is always in the hit path
/// when its child is hit. `AppRuntime` delivers a pointer-down to every listener in the path, topmost first, and
/// then sends that pointer's move and up events only to the listeners that received the down, even after the
/// pointer leaves their bounds.
///
/// Each pointer-down starts a `GestureArena` for this listener. A tap and a vertical drag compete in it. Gesture
/// competition is per listener: nested listeners do not compete with each other yet.
public final class RenderPointerListener: RenderProxyBox {
    /// Called for each pointer-down event that hits this box.
    public var onPointerDown: (@MainActor () -> Void)?

    /// Called for each scroll event that hits this box, with the scroll delta in logical points. Wheel and trackpad
    /// scrolling both arrive as scroll events.
    public var onScroll: (@MainActor (Offset) -> Void)?

    /// Called once when a tap wins the arena on this box.
    public var onTap: (@MainActor () -> Void)?

    /// Called with the vertical movement, in logical points, once a drag starts on this box. The first call carries
    /// the whole distance moved so far.
    public var onVerticalDragUpdate: (@MainActor (Double) -> Void)?

    /// Called once when a vertical drag that started on this box ends.
    public var onVerticalDragEnd: (@MainActor () -> Void)?

    /// Called once when a long press that started on this box wins. Needs the owner's timer to be set, which
    /// `AppRuntime` does.
    public var onLongPress: (@MainActor () -> Void)?

    /// The arena for the current pointer, from its down until its up.
    private var arena: GestureArena?
    private var tapRecognizer: TapRecognizer?
    private var dragRecognizer: VerticalDragRecognizer?
    private var longPressRecognizer: LongPressRecognizer?

    /// Creates a listener with an optional child.
    public init(
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        child: RenderBox? = nil
    ) {
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
        self.onTap = onTap
        self.onVerticalDragUpdate = onVerticalDragUpdate
        self.onVerticalDragEnd = onVerticalDragEnd
        self.onLongPress = onLongPress
        super.init()
        self.child = child
    }

    /// Adds this box to the path after its children, and reports a hit when `position` is inside its bounds.
    public override func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool {
        guard Rect.fromOriginSize(.zero, size).contains(position) else {
            return false
        }
        _ = hitTestChildren(&result, position: position)
        result.add(HitTestEntry(target: self, localPosition: position))
        return true
    }

    /// Handles one pointer event. A down starts a new arena and runs `onPointerDown`. Moves feed the recognisers.
    /// An up resolves the arena. A scroll runs `onScroll`.
    ///
    /// Handlers are copied into the recognisers at each pointer-down, so a change takes effect from the next down.
    @MainActor
    public func handle(_ event: PointerEvent) {
        switch event.phase {
        case .down:
            onPointerDown?()
            let newArena = GestureArena()
            let tap = TapRecognizer(onTap: onTap)
            let drag = VerticalDragRecognizer(onUpdate: onVerticalDragUpdate, onEnd: onVerticalDragEnd)
            arena = newArena
            tapRecognizer = tap
            dragRecognizer = drag
            tap.pointerDown(at: event.position, in: newArena)
            drag.pointerDown(at: event.position, in: newArena)
            if onLongPress != nil {
                let longPress = LongPressRecognizer(
                    schedule: owner?.scheduleGestureWork, onLongPress: onLongPress)
                longPressRecognizer = longPress
                longPress.pointerDown(at: event.position, in: newArena)
            }
        case .move:
            tapRecognizer?.pointerMove(to: event.position)
            dragRecognizer?.pointerMove(to: event.position)
            longPressRecognizer?.pointerMove(to: event.position)
        case .up:
            // The tap decides first: while it is still pending, it wins on a still pointer.
            tapRecognizer?.pointerUp()
            dragRecognizer?.pointerUp()
            longPressRecognizer?.pointerUp()
            arena?.sweep()
            arena = nil
            tapRecognizer = nil
            dragRecognizer = nil
            longPressRecognizer = nil
        case .scroll:
            onScroll?(event.scrollDelta)
        }
    }
}
