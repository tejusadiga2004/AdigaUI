#if os(Linux)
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

/// A toplevel window: `wl_surface`, `xdg_surface` and `xdg_toplevel` (E17-S1-T2).
///
/// The window has no buffer yet. Presentation (E17-S1-T11) attaches one. `init` commits the surface without a buffer
/// and waits for the compositor's first configure, which sets the size. Every configure is acknowledged as it arrives.
///
/// Not thread-safe. Use it on the thread that owns the `WaylandConnection`.
public final class WaylandWindow {
    private let connection: WaylandConnection
    /// The `wl_surface` for this window. Presentation attaches buffers to it.
    public let surface: OpaquePointer
    private let xdgSurface: OpaquePointer
    private let toplevel: OpaquePointer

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
    /// Set when the user or the compositor asks the window to close (`xdg_toplevel.close`). The app decides what to do.
    public private(set) var isCloseRequested = false
    /// The last `xdg_surface.configure` serial acknowledged.
    public private(set) var lastAckedSerial: UInt32?

    /// Listener storage must outlive the proxies it is attached to (see `ListenerStorage`).
    private var surfaceListener: ListenerStorage<xdg_surface_listener>?
    private var toplevelListener: ListenerStorage<xdg_toplevel_listener>?

    private var requestedSize: WaylandSize
    private var pendingSize: WaylandSize?

    /// Creates the window with the title and the requested size, and waits for the first configure.
    public init(connection: WaylandConnection, title: String, width: Int, height: Int) throws {
        self.connection = connection
        self.requestedSize = WaylandSize(width: width, height: height)

        guard let compositor = connection.compositor, let xdgWmBase = connection.xdgWmBase else {
            throw WaylandError.missingGlobal("wl_compositor or xdg_wm_base")
        }
        guard let surface = wl_compositor_create_surface(compositor),
            let xdgSurface = xdg_wm_base_get_xdg_surface(xdgWmBase, surface),
            let toplevel = xdg_surface_get_toplevel(xdgSurface)
        else {
            throw WaylandError.missingGlobal("surface objects")
        }
        self.surface = surface
        self.xdgSurface = xdgSurface
        self.toplevel = toplevel

        let context = Unmanaged.passUnretained(self).toOpaque()

        let surfaceStorage = ListenerStorage(xdg_surface_listener(configure: { data, xdgSurface, serial in
            guard let data else { return }
            let window = Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue()
            window.handleSurfaceConfigure(xdgSurface: xdgSurface, serial: serial)
        }))
        surfaceListener = surfaceStorage
        xdg_surface_add_listener(xdgSurface, surfaceStorage.pointer, context)

        let toplevelStorage = ListenerStorage(xdg_toplevel_listener(
            configure: { data, _, width, height, states in
                guard let data else { return }
                let window = Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue()
                window.handleToplevelConfigure(
                    width: Int(width), height: Int(height),
                    states: WaylandLifecycleRules.states(from: WaylandLifecycleRules.values(from: states)))
            },
            close: { data, _ in
                guard let data else { return }
                let window = Unmanaged<WaylandWindow>.fromOpaque(data).takeUnretainedValue()
                window.isCloseRequested = true
            },
            // libwayland aborts when an event arrives with a NULL listener, so the v4 and v5 events get no-op handlers.
            configure_bounds: { _, _, _, _ in },
            wm_capabilities: { _, _, _ in }))
        toplevelListener = toplevelStorage
        xdg_toplevel_add_listener(toplevel, toplevelStorage.pointer, context)

        xdg_toplevel_set_title(toplevel, title)
        xdg_toplevel_set_app_id(toplevel, "adiga")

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

        // An initial commit with no buffer asks the compositor for the first configure.
        wl_surface_commit(surface)
        try waitForConfigure()
    }

    deinit {
        if let fractionalScale { wp_fractional_scale_v1_destroy(fractionalScale) }
        if let viewport { wp_viewport_destroy(viewport) }
        xdg_toplevel_destroy(toplevel)
        xdg_surface_destroy(xdgSurface)
        wl_surface_destroy(surface)
    }

    /// Changes the title shown in the title bar.
    public func setTitle(_ title: String) {
        xdg_toplevel_set_title(toplevel, title)
        wl_surface_commit(surface)
    }

    /// Dispatches events until the first configure arrives, up to `maxRounds` roundtrips.
    private func waitForConfigure(maxRounds: Int = 10) throws {
        var rounds = 0
        while configuredSize == nil {
            guard rounds < maxRounds else { throw WaylandError.missingGlobal("xdg_surface.configure") }
            _ = wl_display_roundtrip(connection.display)
            rounds += 1
        }
    }

    private func handlePreferredScale(_ value: UInt32) {
        let next = WaylandScaleRules.scale(fromPreferred: value)
        guard next != scale else { return }
        scale = next
        onScaleChange?(next)
    }

    private func handleToplevelConfigure(width: Int, height: Int, states newStates: WaylandWindowStates) {
        if newStates != states {
            states = newStates
            onStatesChange?(newStates)
        }
        // The compositor sends 0 × 0 when the client chooses the size.
        pendingSize = WaylandSize(
            width: width > 0 ? width : requestedSize.width,
            height: height > 0 ? height : requestedSize.height)
    }

    private func handleSurfaceConfigure(xdgSurface: OpaquePointer?, serial: UInt32) {
        // The configure sequence ends here: apply the size from the toplevel configure, then acknowledge.
        let previous = configuredSize
        if let size = pendingSize {
            configuredSize = size
            pendingSize = nil
        } else if configuredSize == nil {
            configuredSize = requestedSize
        }
        if let xdgSurface {
            xdg_surface_ack_configure(xdgSurface, serial)
        }
        lastAckedSerial = serial
        if let previous, let size = configuredSize, previous != size {
            onSizeChange?(size)
        }
    }
}
#endif
