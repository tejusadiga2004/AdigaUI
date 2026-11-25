import AdigaFoundation
import AdigaPlatform

/// Reports pointer events that land on it or its child (Flutter's RenderPointerListener, the M1 subset).
///
/// It is opaque: it is hit anywhere inside its bounds, even over empty space, and it is always in the hit path
/// when its child is hit. `AppRuntime` delivers each pointer event to every listener in the path, topmost first.
/// Not yet: move, up, scroll and gesture arenas (E13).
public final class RenderPointerListener: RenderProxyBox {
    /// Called for each pointer-down event that hits this box.
    public var onPointerDown: (@MainActor () -> Void)?

    /// Called for each scroll event that hits this box, with the scroll delta in logical points. Wheel and trackpad
    /// scrolling both arrive as scroll events.
    public var onScroll: (@MainActor (Offset) -> Void)?

    /// Creates a listener with an optional child.
    public init(
        onPointerDown: (@MainActor () -> Void)? = nil,
        onScroll: (@MainActor (Offset) -> Void)? = nil,
        child: RenderBox? = nil
    ) {
        self.onPointerDown = onPointerDown
        self.onScroll = onScroll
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

    /// Runs `onPointerDown` for a pointer-down event and `onScroll` for a scroll event. Other phases are ignored.
    @MainActor
    public func handle(_ event: PointerEvent) {
        switch event.phase {
        case .down:
            onPointerDown?()
        case .scroll:
            onScroll?(event.scrollDelta)
        case .up, .move:
            break
        }
    }
}
