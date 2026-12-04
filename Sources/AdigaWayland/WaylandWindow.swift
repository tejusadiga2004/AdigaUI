#if os(Linux)
import CLibdecor
import CWayland

/// A size in logical points (the compositor's units).
public struct WaylandSize: Equatable, Sendable {
    public var width: Int
    public var height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}

/// A toplevel window, framed by libdecor (E17-S1-T2). libdecor creates the `xdg_toplevel` and draws the titlebar and
/// buttons when the compositor does not (GNOME). Adiga's `wl_surface` is the content inside that frame.
///
/// The window has no buffer yet. Presentation (E17-S1-T11) attaches one. `init` maps the frame and waits for the
/// compositor's first configure, which sets the size. Each configure is acknowledged by committing the frame.
///
/// Not thread-safe. Use it on the thread that owns the `WaylandConnection`.
public final class WaylandWindow {
    private let connection: WaylandConnection
    /// The `wl_surface` for this window. Presentation attaches buffers to it.
    public let surface: OpaquePointer
    /// The libdecor frame: the xdg toplevel and its decorations. Set in `init`, released in `deinit`.
    private var frame: OpaquePointer?

    /// The size the window should draw at: the compositor's configured size, or the requested size when the
    /// compositor leaves it to the client (0 × 0). Nil until the first configure.
    public private(set) var configuredSize: WaylandSize?
    /// Called on the window's thread when a later configure changes the size (E17-S1-T13). The host uses it to lay out
    /// again and to resize the render target. Not called for the first configure, which `init` waits for.
    public var onSizeChange: ((WaylandSize) -> Void)?
    /// The scale the compositor prefers for this window (1 until the compositor says otherwise). Frames are drawn at
    /// `configuredSize * scale` device pixels (E17-S1-T7).
    public private(set) var scale: Double = 1
    /// Called on the window's thread when the preferred scale changes.
    public var onScaleChange: ((Double) -> Void)?
    /// The `wp_viewport` for this surface, if the compositor has the viewporter. Presentation sets its destination to
    /// the logical size, so a buffer at device scale still covers the window.
    public private(set) var viewport: OpaquePointer?
    private var fractionalScale: OpaquePointer?
    private var fractionalScaleListener: ListenerStorage<wp_fractional_scale_v1_listener>?

    /// The toplevel states from the last configure (focus, maximised, fullscreen, suspended) (E17-S1-T14).
    public private(set) var states = WaylandWindowStates()
    /// Called on the window's thread when the states change.
    public var onStatesChange: ((WaylandWindowStates) -> Void)?
    /// Set when the user or the compositor asks the window to close. The app decides what to do.
    public private(set) var isCloseRequested = false
    /// True once `close()` has removed the window from the screen.
    public private(set) var isClosed = false

    /// libdecor keeps the callback table, so it must outlive the frame (see `ListenerStorage`).
    private var frameListener: ListenerStorage<libdecor_frame_interface>?

    private var requestedSize: WaylandSize

    /// Creates the window with the title and the requested size, and waits for the first configure.
    public init(connection: WaylandConnection, title: String, width: Int, height: Int) throws {
        self.connection = connection
        self.requestedSize = WaylandSize(width: width, height: height)

        guard let compositor = connection.compositor else {
            throw WaylandError.missingGlobal("wl_compositor")
        }
        guard let decorator = connection.decorator else {
            throw WaylandError.missingGlobal("libdecor")
        }
        guard let surface = wl_compositor_create_surface(compositor) else {
            throw WaylandError.missingGlobal("wl_surface")
        }
        self.surface = surface

        let context = Unmanaged.passUnretained(self).toOpaque()
        // libdecor passes the frame and its arguments first and the user data last.
        var interface = libdecor_frame_interface()
        interface.configure = { frame, configuration, data in
            guard let data, let frame else { return }
            Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue()
                .handleConfigure(frame: frame, configuration: configuration)
        }
        interface.close = { _, data in
            guard let data else { return }
            Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue().isCloseRequested = true
        }
        // libdecor asks for a surface commit when its decorations use synchronous subsurfaces.
        interface.commit = { _, data in
            guard let data else { return }
            wl_surface_commit(Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue().surface)
        }
        // Popups are not used by the embedder, but libdecor may call this, so it gets a no-op.
        interface.dismiss_popup = { _, _, _ in }
        let listener = ListenerStorage(interface)
        frameListener = listener

        guard let frame = libdecor_decorate(decorator, surface, listener.pointer, context) else {
            throw WaylandError.missingGlobal("libdecor frame")
        }
        self.frame = frame

        libdecor_frame_set_title(frame, title)
        libdecor_frame_set_app_id(frame, "adiga")

        if let viewporter = connection.viewporter {
            viewport = wp_viewporter_get_viewport(viewporter, surface)
        }
        if let manager = connection.fractionalScaleManager {
            let storage = ListenerStorage(wp_fractional_scale_v1_listener(preferred_scale: { data, _, value in
                guard let data else { return }
                Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue().handlePreferredScale(value)
            }))
            fractionalScaleListener = storage
            fractionalScale = wp_fractional_scale_manager_v1_get_fractional_scale(manager, surface)
            if let fractionalScale {
                wp_fractional_scale_v1_add_listener(fractionalScale, storage.pointer, context)
            }
        }

        // Mapping commits the surface with no buffer, which asks the compositor for the first configure.
        libdecor_frame_map(frame)
        try waitForConfigure()
    }

    deinit {
        if let fractionalScale { wp_fractional_scale_v1_destroy(fractionalScale) }
        if let viewport { wp_viewport_destroy(viewport) }
        if let frame { libdecor_frame_unref(frame) }
        wl_surface_destroy(surface)
    }

    /// Removes the window from the screen (E22-S1-T7). The surface is unmapped and the libdecor frame is released, so the
    /// compositor drops the toplevel. Nothing is presented to the window afterwards.
    public func close() {
        guard !isClosed else { return }
        isClosed = true
        wl_surface_attach(surface, nil, 0, 0)
        wl_surface_commit(surface)
        if let frame { libdecor_frame_unref(frame) }
        frame = nil
    }

    /// Changes the title shown in the titlebar.
    public func setTitle(_ title: String) {
        guard let frame else { return }
        libdecor_frame_set_title(frame, title)
    }

    /// Dispatches events until the first configure arrives, up to `maxRounds` roundtrips.
    private func waitForConfigure(maxRounds: Int = 10) throws {
        var rounds = 0
        while configuredSize == nil {
            guard rounds < maxRounds else { throw WaylandError.missingGlobal("libdecor configure") }
            connection.roundtrip()
            rounds += 1
        }
    }

    private func handlePreferredScale(_ value: UInt32) {
        let next = WaylandScaleRules.scale(fromPreferred: value)
        guard next != scale else { return }
        scale = next
        onScaleChange?(next)
    }

    /// Applies a configure: the window state, then the size, then the commit that acknowledges it.
    private func handleConfigure(frame: OpaquePointer, configuration: OpaquePointer?) {
        var width: Int32 = 0
        var height: Int32 = 0
        let hasSize = libdecor_configuration_get_content_size(configuration, frame, &width, &height)

        var windowState = libdecor_window_state(rawValue: 0)
        _ = libdecor_configuration_get_window_state(configuration, &windowState)
        let bits = windowState.rawValue
        let newStates = WaylandWindowStates(
            isActivated: bits & LIBDECOR_WINDOW_STATE_ACTIVE.rawValue != 0,
            isMaximized: bits & LIBDECOR_WINDOW_STATE_MAXIMIZED.rawValue != 0,
            isFullscreen: bits & LIBDECOR_WINDOW_STATE_FULLSCREEN.rawValue != 0,
            isSuspended: bits & LIBDECOR_WINDOW_STATE_SUSPENDED.rawValue != 0)
        if newStates != states {
            states = newStates
            onStatesChange?(newStates)
        }

        // Without a size (0 × 0) the compositor leaves it to the client, so the requested size is used.
        let size = hasSize && width > 0 && height > 0
            ? WaylandSize(width: Int(width), height: Int(height))
            : requestedSize
        let previous = configuredSize
        configuredSize = size

        // Committing the frame acknowledges the configure. The content size is the new state.
        if let state = libdecor_state_new(Int32(size.width), Int32(size.height)) {
            libdecor_frame_commit(frame, state, configuration)
            libdecor_state_free(state)
        }
        if let previous, previous != size {
            onSizeChange?(size)
        }
    }
}
#endif
