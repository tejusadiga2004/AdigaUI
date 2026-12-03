#if os(Linux)
import AdigaFoundation
import AdigaPlatform
import CWayland

/// Conversions from Wayland's pointer units to the framework's, kept apart so they can be tested without a compositor
/// (E17-S1-T5).
public enum WaylandPointerRules {
    /// `BTN_LEFT`, `BTN_RIGHT` and `BTN_MIDDLE` from `linux/input-event-codes.h`. Other buttons are not reported.
    public static func button(forLinuxCode code: UInt32) -> PointerButton? {
        switch code {
        case 0x110: .primary
        case 0x111: .secondary
        case 0x112: .middle
        default: nil
        }
    }

    /// A `wl_fixed_t` (24.8 fixed point) as a double.
    public static func logical(fromFixed value: Int32) -> Double {
        Double(value) / 256
    }

    /// The scroll delta in the framework's convention, which matches the Windows host: a positive `dy` is the wheel
    /// turned forward (scrolling up). Wayland reports a positive vertical value for scrolling down, so the sign flips.
    /// A positive `dx` is rightward on both.
    public static func scrollDelta(vertical: Double, horizontal: Double) -> Offset {
        Offset(dx: horizontal, dy: -vertical)
    }
}

/// Pointer input for a Wayland seat (E17-S1-T5). It is created when the seat has a pointer, and it turns `wl_pointer`
/// events into `PlatformEvent.pointer` values.
///
/// `wl_pointer` belongs to the seat, not to one window. Each event is reported with the surface that has the pointer
/// focus (`onEvent`'s first argument), so the host can route it to the right window.
///
/// Rules:
/// - Motion with no button down is `.hover`; with a button down it is `.move`.
/// - Each `wl_pointer.frame` ends one group of axis events. The scroll for a group is reported once, as `.scroll`.
/// - Leaving a surface reports `.exit` and clears the buttons held, since their releases may not arrive.
///
/// Thread-confined: use it on the thread that owns the `WaylandConnection`.
public final class WaylandPointer {
    /// `WL_SEAT_CAPABILITY_POINTER`.
    public static let pointerCapability: UInt32 = 1

    private let connection: WaylandConnection
    private var pointer: OpaquePointer?
    /// libwayland keeps the listener pointer for the life of the pointer object, so the storage lives here.
    private var listener: ListenerStorage<wl_pointer_listener>?

    private var focusedSurface: OpaquePointer?
    /// The serial of the last `wl_pointer.enter`. Cursor changes (E17-S1-T9) must echo it.
    public private(set) var enterSerial: UInt32 = 0
    /// The `wl_pointer` object, for requests such as `wp_cursor_shape_manager_v1.get_pointer`.
    public var pointerObject: OpaquePointer? { pointer }
    private var position = Offset.zero
    private var buttonsHeld = 0
    private var pendingVertical = 0.0
    private var pendingHorizontal = 0.0
    private var hasPendingScroll = false

    /// Receives each event with the surface it belongs to. Called on the connection's thread.
    public var onEvent: ((OpaquePointer?, PlatformEvent) -> Void)?

    /// Called when the pointer enters a surface, after `enterSerial` is updated. The cursor uses it to set the shape
    /// again: the last cursor set on a surface (such as libdecor's resize cursor on a frame edge) stays until the client
    /// sets another.
    public var onEnter: ((OpaquePointer?) -> Void)?

    /// Gets the pointer from the seat. Throws when the seat has no pointer capability yet.
    public init(connection: WaylandConnection) throws {
        self.connection = connection
        guard connection.seatCapabilities & Self.pointerCapability != 0, let seat = connection.seat else {
            throw WaylandError.missingGlobal("wl_seat pointer")
        }
        guard let pointer = wl_seat_get_pointer(seat) else {
            throw WaylandError.missingGlobal("wl_seat_get_pointer")
        }
        self.pointer = pointer
        let storage = ListenerStorage(Self.makeListener())
        listener = storage
        wl_pointer_add_listener(pointer, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
    }

    deinit {
        guard let pointer else { return }
        // `wl_pointer.release` exists from version 3. Older seats only have the local destroy.
        if wl_proxy_get_version(pointer) >= 3 {
            wl_pointer_release(pointer)
        } else {
            wl_proxy_destroy(pointer)
        }
    }

    private func emit(_ phase: PointerPhase, button: PointerButton = .primary, scroll: Offset = .zero) {
        let event = PointerEvent(phase: phase, position: position, scrollDelta: scroll, button: button)
        onEvent?(focusedSurface, .pointer(event))
    }

    private func handleEnter(serial: UInt32, surface: OpaquePointer?, x: Int32, y: Int32) {
        enterSerial = serial
        focusedSurface = surface
        position = Offset(dx: WaylandPointerRules.logical(fromFixed: x), dy: WaylandPointerRules.logical(fromFixed: y))
        onEnter?(surface)
        emit(.hover)
    }

    private func handleLeave() {
        emit(.exit)
        buttonsHeld = 0
        focusedSurface = nil
    }

    private func handleMotion(x: Int32, y: Int32) {
        position = Offset(dx: WaylandPointerRules.logical(fromFixed: x), dy: WaylandPointerRules.logical(fromFixed: y))
        emit(buttonsHeld > 0 ? .move : .hover)
    }

    private func handleButton(serial: UInt32, code: UInt32, pressed: Bool) {
        if pressed { connection.lastInputSerial = serial }
        guard let button = WaylandPointerRules.button(forLinuxCode: code) else { return }
        if pressed {
            buttonsHeld += 1
            emit(.down, button: button)
        } else {
            buttonsHeld = max(0, buttonsHeld - 1)
            emit(.up, button: button)
        }
    }

    private func handleAxis(vertical: Bool, value: Int32) {
        let points = WaylandPointerRules.logical(fromFixed: value)
        if vertical {
            pendingVertical += points
        } else {
            pendingHorizontal += points
        }
        hasPendingScroll = true
    }

    private func handleFrame() {
        guard hasPendingScroll else { return }
        let delta = WaylandPointerRules.scrollDelta(vertical: pendingVertical, horizontal: pendingHorizontal)
        pendingVertical = 0
        pendingHorizontal = 0
        hasPendingScroll = false
        emit(.scroll, scroll: delta)
    }

    private static func makeListener() -> wl_pointer_listener {
        wl_pointer_listener(
            enter: { data, _, serial, surface, x, y in
                guard let data else { return }
                let pointer = Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue()
                pointer.handleEnter(serial: serial, surface: surface, x: x, y: y)
            },
            leave: { data, _, _, _ in
                guard let data else { return }
                Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue().handleLeave()
            },
            motion: { data, _, _, x, y in
                guard let data else { return }
                Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue().handleMotion(x: x, y: y)
            },
            button: { data, _, serial, _, code, state in
                guard let data else { return }
                let pressed = state == WL_POINTER_BUTTON_STATE_PRESSED.rawValue
                Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue()
                    .handleButton(serial: serial, code: code, pressed: pressed)
            },
            axis: { data, _, _, axis, value in
                guard let data else { return }
                let vertical = axis == WL_POINTER_AXIS_VERTICAL_SCROLL.rawValue
                Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue().handleAxis(vertical: vertical, value: value)
            },
            frame: { data, _ in
                guard let data else { return }
                Unmanaged<WaylandPointer>.fromOpaque(data).takeUnretainedValue().handleFrame()
            },
            // The events below carry details the framework does not use yet. libwayland aborts on a NULL entry, so each
            // gets a no-op handler.
            axis_source: { _, _, _ in },
            axis_stop: { _, _, _, _ in },
            axis_discrete: { _, _, _, _ in },
            axis_value120: { _, _, _, _ in },
            axis_relative_direction: { _, _, _, _ in }
        )
    }
}
#endif
