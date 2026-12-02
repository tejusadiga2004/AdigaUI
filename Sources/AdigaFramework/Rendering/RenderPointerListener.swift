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

    /// Called once when a tap wins the arena on this box, with where the pointer went down, in this box's coordinates.
    public var onTapAt: (@MainActor (Offset) -> Void)?

    /// Where the current pointer went down, in this box's coordinates. Set by `AppRuntime` before `handle`.
    public var downLocalPosition: Offset = .zero

    /// Called when the secondary (right) button is released over this box. Only the innermost box with this handler
    /// under the pointer receives it, so a context menu opens once.
    public var onSecondaryTap: (@MainActor () -> Void)?

    /// Called with the vertical movement, in logical points, once a drag starts on this box. The first call carries
    /// the whole distance moved so far.
    public var onVerticalDragUpdate: (@MainActor (Double) -> Void)?

    /// Called once when a vertical drag that started on this box ends.
    public var onVerticalDragEnd: (@MainActor () -> Void)?

    /// Called with the horizontal movement, in logical points, once a horizontal drag starts on this box. The first
    /// call carries the whole distance moved so far.
    public var onHorizontalDragUpdate: (@MainActor (Double) -> Void)?

    /// Called once when a horizontal drag that started on this box ends.
    public var onHorizontalDragEnd: (@MainActor () -> Void)?

    /// Called with the window position of a secondary-button release on this box. The innermost box with this handler
    /// gets it, as with `onSecondaryTap`; use the position to open a context menu at the pointer.
    public var onSecondaryTapAt: (@MainActor (Offset) -> Void)?

    /// Called once when a long press that started on this box wins. Needs the owner's timer to be set, which
    /// `AppRuntime` does.
    public var onLongPress: (@MainActor () -> Void)?

    /// Called once when two taps close together land on this box. While it is set, a single tap waits for the
    /// double-tap window before `onTap` fires.
    public var onDoubleTap: (@MainActor () -> Void)?

    /// Called for each trackpad pinch step that hits this box, with the change in scale as a fraction (0.1 is ten
    /// percent larger). Mouse input never reports pinches.
    public var onMagnify: (@MainActor (Double) -> Void)?

    /// Called when the pointer moves onto this box with no button down. `AppRuntime` tracks which boxes are hovered.
    public var onHoverEnter: (@MainActor () -> Void)?

    /// Called when the pointer moves off this box, or leaves the window.
    public var onHoverExit: (@MainActor () -> Void)?

    /// The cursor shown while the pointer is over this box. The innermost box that sets one wins.
    public var hoverCursor: CursorShape?

    /// Whether this box wants hover events at all. `AppRuntime` only tracks hover for these.
    public var hasHoverHandlers: Bool { onHoverEnter != nil || onHoverExit != nil || hoverCursor != nil }

    /// The arena for the current pointer, from its down until its up.
    private var arena: GestureArena?
    /// `true` when this listener made its own arena at pointer-down, so it resolves it at pointer-up.
    private var ownsArena = false
    private var tapRecognizer: TapRecognizer?
    private var dragRecognizer: VerticalDragRecognizer?
    private var horizontalDragRecognizer: HorizontalDragRecognizer?
    private var longPressRecognizer: LongPressRecognizer?
    /// Shared by every press on this box, so it can pair two taps.
    private var doubleTapDetector: DoubleTapDetector?

    /// Creates a listener with an optional child.
    public init(
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        onTap: (@MainActor () -> Void)? = nil,
        onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
        onVerticalDragEnd: (@MainActor () -> Void)? = nil,
        onLongPress: (@MainActor () -> Void)? = nil,
        onDoubleTap: (@MainActor () -> Void)? = nil,
        onMagnify: (@MainActor (Double) -> Void)? = nil,
        onHoverEnter: (@MainActor () -> Void)? = nil,
        onHoverExit: (@MainActor () -> Void)? = nil,
        hoverCursor: CursorShape? = nil,
        child: RenderBox? = nil
    ) {
        self.onMagnify = onMagnify
        self.onHoverEnter = onHoverEnter
        self.onHoverExit = onHoverExit
        self.hoverCursor = hoverCursor
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
        self.onTap = onTap
        self.onVerticalDragUpdate = onVerticalDragUpdate
        self.onVerticalDragEnd = onVerticalDragEnd
        self.onLongPress = onLongPress
        self.onDoubleTap = onDoubleTap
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

    /// Called by `AppRuntime` when the pointer moves onto this box.
    @MainActor
    public func enterHover() {
        onHoverEnter?()
    }

    /// Called by `AppRuntime` when the pointer moves off this box, or leaves the window.
    @MainActor
    public func exitHover() {
        onHoverExit?()
    }

    /// Handles one pointer event on its own: a down starts a private arena, and an up resolves it. `AppRuntime` uses
    /// `handle(_:arena:)` instead, so every listener under the pointer competes in one arena.
    @MainActor
    public func handle(_ event: PointerEvent) {
        handle(event, arena: nil)
    }

    /// Handles one pointer event. A down joins `sharedArena`, or starts a private arena when it is nil, and runs
    /// `onPointerDown`. Moves feed the recognisers. An up resolves the private arena; a shared arena is resolved by its
    /// owner, after every listener has seen the up. A scroll runs `onScroll`.
    ///
    /// A recogniser exists only when its handler does, so a listener without a tap handler never wins a tap.
    /// Handlers are copied into the recognisers at each pointer-down, so a change takes effect from the next down.
    @MainActor
    public func handle(_ event: PointerEvent, arena sharedArena: GestureArena?) {
        switch event.phase {
        case .down:
            onPointerDown?()
            let joined = sharedArena ?? GestureArena()
            ownsArena = sharedArena == nil
            arena = joined
            if onTap != nil || onTapAt != nil || onDoubleTap != nil {
                let detector = doubleTapDetector ?? DoubleTapDetector(schedule: owner?.scheduleGestureWork)
                doubleTapDetector = detector
                if let onTapAt {
                    let plain = onTap
                    let local = downLocalPosition
                    detector.onTap = {
                        plain?()
                        onTapAt(local)
                    }
                } else {
                    detector.onTap = onTap
                }
                detector.onDoubleTap = onDoubleTap
                let position = event.position
                let tap = TapRecognizer(onTap: { detector.tapRecognised(at: position) })
                tapRecognizer = tap
                tap.pointerDown(at: event.position, in: joined)
            }
            if onVerticalDragUpdate != nil || onVerticalDragEnd != nil {
                let drag = VerticalDragRecognizer(onUpdate: onVerticalDragUpdate, onEnd: onVerticalDragEnd)
                dragRecognizer = drag
                drag.pointerDown(at: event.position, in: joined)
            }
            if onHorizontalDragUpdate != nil || onHorizontalDragEnd != nil {
                let drag = HorizontalDragRecognizer(onUpdate: onHorizontalDragUpdate, onEnd: onHorizontalDragEnd)
                horizontalDragRecognizer = drag
                drag.pointerDown(at: event.position, in: joined)
            }
            if onLongPress != nil {
                let longPress = LongPressRecognizer(
                    schedule: owner?.scheduleGestureWork, onLongPress: onLongPress)
                longPressRecognizer = longPress
                longPress.pointerDown(at: event.position, in: joined)
            }
        case .move:
            tapRecognizer?.pointerMove(to: event.position)
            dragRecognizer?.pointerMove(to: event.position)
            horizontalDragRecognizer?.pointerMove(to: event.position)
            longPressRecognizer?.pointerMove(to: event.position)
        case .up:
            // The tap decides first: while it is still pending, it wins on a still pointer. In a shared arena the
            // innermost listener is first in line, so it wins over the listeners that contain it.
            tapRecognizer?.pointerUp()
            dragRecognizer?.pointerUp()
            horizontalDragRecognizer?.pointerUp()
            longPressRecognizer?.pointerUp()
            if ownsArena {
                arena?.sweep()
            }
            ownsArena = false
            arena = nil
            tapRecognizer = nil
            dragRecognizer = nil
            longPressRecognizer = nil
        case .scroll:
            onScroll?(event.scrollDelta)
        case .magnify:
            onMagnify?(event.magnification)
        case .hover, .exit:
            // Hover is tracked by `AppRuntime`, which calls `enterHover()` and `exitHover()`.
            break
        }
    }
}
