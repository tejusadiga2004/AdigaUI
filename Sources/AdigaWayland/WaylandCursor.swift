#if os(Linux)
import AdigaPlatform
import CWayland

/// Cursor shape conversions for Wayland (E17-S1-T9), kept apart so they can be tested without a compositor.
public enum WaylandCursorRules {
    /// The `wp_cursor_shape_device_v1` shape for a framework cursor. Each value is the protocol's enum value.
    public static func shape(for cursor: CursorShape) -> UInt32 {
        switch cursor {
        case .arrow: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_DEFAULT.rawValue
        case .pointingHand: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_POINTER.rawValue
        case .iBeam: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_TEXT.rawValue
        case .crosshair: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_CROSSHAIR.rawValue
        case .resizeHorizontal: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_EW_RESIZE.rawValue
        case .resizeVertical: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_NS_RESIZE.rawValue
        case .notAllowed: WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_NOT_ALLOWED.rawValue
        }
    }
}

/// The cursor state and the `wp_cursor_shape_device_v1` object. `WaylandCursor` (main actor) forwards to it. This type is
/// not main-actor isolated, so its `deinit` can destroy the device (the same pattern as `WaylandClipboardCore`).
final class WaylandCursorCore {
    private let connection: WaylandConnection
    private let pointer: WaylandPointer
    private var device: OpaquePointer?
    /// The shape the framework asked for last. The arrow until the app sets another.
    private var requested = WaylandCursorRules.shape(for: .arrow)
    /// The shape last sent to the compositor, or nil when it must be sent again (after the pointer enters a surface).
    private var current: UInt32?

    init(connection: WaylandConnection, pointer: WaylandPointer) throws {
        self.connection = connection
        self.pointer = pointer
        guard let manager = connection.cursorShapeManager, let object = pointer.pointerObject else {
            throw WaylandError.missingGlobal("wp_cursor_shape_manager_v1 or wl_pointer")
        }
        guard let device = wp_cursor_shape_manager_v1_get_pointer(manager, object) else {
            throw WaylandError.missingGlobal("wp_cursor_shape_manager_v1_get_pointer")
        }
        self.device = device
    }

    deinit {
        if let device { wp_cursor_shape_device_v1_destroy(device) }
    }

    func set(_ cursor: CursorShape) {
        requested = WaylandCursorRules.shape(for: cursor)
        send()
    }

    /// Called when the pointer enters a surface. Sends the requested shape again with the new enter serial, because the
    /// shape on the pointer may have been changed by another surface (libdecor sets resize cursors on frame edges).
    func pointerEntered() {
        current = nil
        send()
    }

    private func send() {
        guard let device else { return }
        // Skip the request when the shape is already set. The compositor needs the enter serial, so only set while the
        // pointer is over a surface.
        guard requested != current, pointer.enterSerial != 0 else { return }
        wp_cursor_shape_device_v1_set_shape(device, pointer.enterSerial, requested)
        current = requested
        _ = wl_display_flush(connection.display)
    }
}

/// The cursor for a Wayland window (E17-S1-T9). It sets the pointer's shape through `wp_cursor_shape_v1`, so the
/// compositor draws the cursor. Without the protocol, `init` throws and the cursor stays as the compositor draws it.
/// Main actor, as `CursorSetting` requires; the Wayland work is in `WaylandCursorCore`.
@MainActor
public final class WaylandCursor: CursorSetting {
    private let core: WaylandCursorCore

    /// Fails when the compositor has no `wp_cursor_shape_manager_v1` or the seat has no pointer yet.
    public init(connection: WaylandConnection, pointer: WaylandPointer) throws {
        core = try WaylandCursorCore(connection: connection, pointer: pointer)
    }

    public func setCursor(_ shape: CursorShape) {
        core.set(shape)
    }
}
#endif
