#if os(Linux)
import AdigaPlatform
import CWayland
import CWaylandCursor
import Foundation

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

    /// The X cursor theme name for a framework cursor, used when the compositor has no cursor-shape protocol.
    public static func themeName(for cursor: CursorShape) -> String {
        switch cursor {
        case .arrow: "left_ptr"
        case .pointingHand: "hand2"
        case .iBeam: "xterm"
        case .crosshair: "crosshair"
        case .resizeHorizontal: "sb_h_double_arrow"
        case .resizeVertical: "sb_v_double_arrow"
        case .notAllowed: "not-allowed"
        }
    }
}

/// The cursor state for the pointer. `WaylandCursor` (main actor) forwards to it. This type is not main-actor isolated,
/// so its `deinit` can release its objects (the same pattern as `WaylandClipboardCore`).
///
/// Two paths set the pointer image. With `wp_cursor_shape_v1` the compositor draws the named shape. Without it (GNOME
/// does not offer the protocol), the cursor image from the desktop's XCursor theme is attached to a surface and given
/// with `wl_pointer.set_cursor`. The theme is loaded at the window's scale, so the image is crisp on HiDPI screens.
final class WaylandCursorCore {
    private let connection: WaylandConnection
    private let pointer: WaylandPointer
    /// The scale of the window under the pointer, read each time the image is sent. Set by the owner after `init`.
    var scale: () -> Double
    private var device: OpaquePointer?
    /// Fallback path: the theme, the size it was loaded at, and the surface the cursor image is attached to.
    private var theme: OpaquePointer?
    private var themeSize = 0
    private var cursorSurface: OpaquePointer?
    private var cursorViewport: OpaquePointer?
    /// The scale the image on the surface was prepared for.
    private var preparedScale = 0.0
    /// The shape the framework asked for last. The arrow until the app sets another.
    private var requested: CursorShape = .arrow
    /// The shape last sent to the compositor, or nil when it must be sent again (after the pointer enters a surface).
    private var current: CursorShape?

    init(connection: WaylandConnection, pointer: WaylandPointer, scale: @escaping () -> Double = { 1 }) throws {
        self.connection = connection
        self.pointer = pointer
        self.scale = scale
        guard let object = pointer.pointerObject else {
            throw WaylandError.missingGlobal("wl_pointer")
        }
        if let manager = connection.cursorShapeManager,
            let device = wp_cursor_shape_manager_v1_get_pointer(manager, object)
        {
            self.device = device
            return
        }
        // No cursor-shape protocol: fall back to the theme's cursor images.
        guard let compositor = connection.compositor, let surface = wl_compositor_create_surface(compositor) else {
            throw WaylandError.missingGlobal("wp_cursor_shape_manager_v1 or wl_compositor")
        }
        cursorSurface = surface
        if let viewporter = connection.viewporter {
            cursorViewport = wp_viewporter_get_viewport(viewporter, surface)
        }
    }

    deinit {
        if let device { wp_cursor_shape_device_v1_destroy(device) }
        if let cursorViewport { wp_viewport_destroy(cursorViewport) }
        if let cursorSurface { wl_surface_destroy(cursorSurface) }
        if let theme { wl_cursor_theme_destroy(theme) }
    }

    func set(_ cursor: CursorShape) {
        requested = cursor
        send()
    }

    /// Called when the pointer enters a surface. Sends the requested shape again with the new enter serial, because the
    /// shape on the pointer may have been changed by another surface (libdecor sets resize cursors on frame edges).
    func pointerEntered() {
        current = nil
        send()
    }

    private func send() {
        // The compositor needs the enter serial, so only set while the pointer is over a surface.
        guard pointer.enterSerial != 0 else { return }
        if let device {
            guard current != requested else { return }
            wp_cursor_shape_device_v1_set_shape(device, pointer.enterSerial, WaylandCursorRules.shape(for: requested))
        } else {
            // A scale change needs the image again, so the check also compares the scale it was prepared for.
            guard current != requested || preparedScale != scale() else { return }
            guard sendThemeImage() else { return }
        }
        current = requested
        _ = wl_display_flush(connection.display)
    }

    /// Loads the theme at the window's scale (reloading it when the scale changes), attaches the image to the cursor
    /// surface and gives it to the pointer. False when there is no image.
    private func sendThemeImage() -> Bool {
        guard let cursorSurface, let pointerObject = pointer.pointerObject, let shm = connection.shm else { return false }
        let scale = max(1, scale())
        guard loadTheme(pixelSize: Int((Double(WaylandCursorSettings.baseSize) * scale).rounded()), shm: shm) else {
            return false
        }
        let name = WaylandCursorRules.themeName(for: requested)
        guard let theme,
            let cursor = wl_cursor_theme_get_cursor(theme, name) ?? wl_cursor_theme_get_cursor(theme, "left_ptr"),
            cursor.pointee.image_count > 0,
            let image = cursor.pointee.images[0]
        else { return false }

        // Pixels are shown at pixels / scale points. An integer scale is a buffer scale. A fractional one uses the
        // viewport, when the compositor has it, to set the size in points.
        let width = Int32(image.pointee.width), height = Int32(image.pointee.height)
        let integerScale = scale.rounded() == scale
        if integerScale {
            wl_surface_set_buffer_scale(cursorSurface, Int32(scale))
        } else if let cursorViewport {
            wp_viewport_set_destination(
                cursorViewport, Int32(WaylandScaleRules.logicalSize(pixels: Int(width), scale: scale)),
                Int32(WaylandScaleRules.logicalSize(pixels: Int(height), scale: scale)))
        }
        wl_surface_attach(cursorSurface, wl_cursor_image_get_buffer(image), 0, 0)
        wl_surface_damage(cursorSurface, 0, 0, width, height)
        wl_surface_commit(cursorSurface)
        wl_pointer_set_cursor(
            pointerObject, pointer.enterSerial, cursorSurface,
            Int32((Double(image.pointee.hotspot_x) / scale).rounded()),
            Int32((Double(image.pointee.hotspot_y) / scale).rounded()))
        preparedScale = scale
        return true
    }

    /// Loads the desktop's cursor theme at `pixelSize`, unless that size is already loaded.
    private func loadTheme(pixelSize: Int, shm: OpaquePointer) -> Bool {
        if theme != nil, themeSize == pixelSize { return true }
        if let theme { wl_cursor_theme_destroy(theme) }
        theme = wl_cursor_theme_load(WaylandCursorSettings.themeName, Int32(pixelSize), shm)
        themeSize = pixelSize
        return theme != nil
    }
}

/// The desktop's cursor theme and size, from `XCURSOR_THEME` and `XCURSOR_SIZE`, then GNOME's `cursor-theme` and
/// `cursor-size`. The defaults are the XCursor default theme at 24 points.
enum WaylandCursorSettings {
    static let themeName: String? = {
        let environment = ProcessInfo.processInfo.environment
        if let name = environment["XCURSOR_THEME"], !name.isEmpty { return name }
        // gsettings prints the name in quotes with a line break: 'Yaru'
        guard let text = WaylandSystemInfo.gsetting("cursor-theme") else { return nil }
        let name = text.trimmingCharacters(in: CharacterSet(charactersIn: "'\n "))
        return name.isEmpty ? nil : name
    }()

    static let baseSize: Int = {
        let environment = ProcessInfo.processInfo.environment
        if let size = Int(environment["XCURSOR_SIZE"] ?? "") { return size }
        if let text = WaylandSystemInfo.gsetting("cursor-size"), let size = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return size
        }
        return 24
    }()
}

/// The cursor for a Wayland window (E17-S1-T9). It sets the pointer's image through `wp_cursor_shape_v1`, or through the
/// theme's cursor image when that protocol is missing. Without either, `init` throws and the cursor stays as the
/// compositor draws it. Main actor, as `CursorSetting` requires; the Wayland work is in `WaylandCursorCore`.
@MainActor
public final class WaylandCursor: CursorSetting {
    private let core: WaylandCursorCore

    /// Fails when the seat has no pointer, or when neither the cursor-shape protocol nor a cursor theme is available.
    public init(connection: WaylandConnection, pointer: WaylandPointer, scale: @escaping () -> Double = { 1 }) throws {
        core = try WaylandCursorCore(connection: connection, pointer: pointer, scale: scale)
    }

    public func setCursor(_ shape: CursorShape) {
        core.set(shape)
    }
}
#endif
