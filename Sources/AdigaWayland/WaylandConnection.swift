#if os(Linux)
import CLibdecor
import CWayland
#if canImport(Glibc)
import Glibc
#endif

/// Errors from `WaylandConnection.init`.
public enum WaylandError: Error, Equatable {
    /// No compositor is reachable (WAYLAND_DISPLAY is unset or the socket refuses the connection).
    case noCompositor
    /// The compositor does not advertise a global this embedder needs. Carries the interface name.
    case missingGlobal(String)
}

/// A connection to the Wayland compositor and the globals the embedder uses (E17-S1-T1).
///
/// Required globals (`wl_compositor`, `wl_shm`, `xdg_wm_base`) make `init` throw when missing. Optional globals are nil
/// when the compositor does not offer them. The versions bound are the lower of the advertised version and the version
/// this code was written for. Event dispatch (E17-S1-T12) is not here yet: `init` only dispatches enough to receive the
/// globals and answer the compositor's xdg ping.
///
/// Not thread-safe. Use it on the thread that runs the host's run loop.
public final class WaylandConnection {
    /// Highest version this code is written for, per interface. Bound version = min(advertised, this).
    private static let supported: [String: UInt32] = [
        "wl_compositor": 6,
        "wl_shm": 1,
        "wl_subcompositor": 1,
        "xdg_wm_base": 6,
        "wl_seat": 8,
        "wl_data_device_manager": 3,
        "wp_viewporter": 1,
        "wp_fractional_scale_manager_v1": 1,
        "wp_cursor_shape_manager_v1": 1,
        "zwp_text_input_manager_v3": 1,
    ]

    public let display: OpaquePointer
    private var registry: OpaquePointer?
    /// Listener storage must outlive the proxies it is attached to (see `ListenerStorage`).
    private var registryListener: ListenerStorage<wl_registry_listener>?
    private var pingListener: ListenerStorage<xdg_wm_base_listener>?
    private var seatListener: ListenerStorage<wl_seat_listener>?
    /// The libdecor context that frames every window (titlebar and buttons). Its error callback is kept alive here.
    private(set) var decorator: OpaquePointer?
    private var decoratorListener: ListenerStorage<libdecor_interface>?

    /// The seat's capability bits (`WL_SEAT_CAPABILITY_*`: 1 pointer, 2 keyboard, 4 touch). Zero until the seat sends them.
    public private(set) var seatCapabilities: UInt32 = 0
    /// The serial of the last key or button press. Requests that need a recent user action (for example setting the
    /// clipboard selection) pass it.
    public internal(set) var lastInputSerial: UInt32 = 0
    /// Called on the connection's thread each time the seat sends its capabilities.
    public var onSeatCapabilities: ((UInt32) -> Void)?

    public private(set) var compositor: OpaquePointer?
    public private(set) var shm: OpaquePointer?
    /// Makes subsurfaces. Optional: without it, native surfaces cannot sit beneath the window's own.
    public private(set) var subcompositor: OpaquePointer?
    public private(set) var xdgWmBase: OpaquePointer?
    public private(set) var seat: OpaquePointer?
    public private(set) var dataDeviceManager: OpaquePointer?
    public private(set) var viewporter: OpaquePointer?
    public private(set) var fractionalScaleManager: OpaquePointer?
    public private(set) var cursorShapeManager: OpaquePointer?
    public private(set) var textInputManager: OpaquePointer?

    /// The version bound for each interface that was bound, keyed by interface name.
    public private(set) var boundVersions: [String: UInt32] = [:]

    /// Connects to the compositor named by WAYLAND_DISPLAY and binds the globals.
    public init() throws {
        guard let display = wl_display_connect(nil) else { throw WaylandError.noCompositor }
        self.display = display

        guard let registry = wl_display_get_registry(display) else {
            wl_display_disconnect(display)
            throw WaylandError.noCompositor
        }
        self.registry = registry

        let listener = ListenerStorage(wl_registry_listener(
            global: { data, _, name, iface, version in
                guard let data, let iface else { return }
                let connection = Unmanaged<WaylandConnection>.fromOpaque(data).takeUnretainedValue()
                connection.handleGlobal(name: name, interface: String(cString: iface), advertised: version)
            },
            global_remove: { _, _, _ in }))
        registryListener = listener
        wl_registry_add_listener(registry, listener.pointer, Unmanaged.passUnretained(self).toOpaque())

        // First roundtrip: the compositor announces its globals. Second: the bound objects send their first events
        // (for example the wl_shm formats).
        _ = wl_display_roundtrip(display)
        _ = wl_display_roundtrip(display)

        guard compositor != nil else { throw failure("wl_compositor") }
        guard shm != nil else { throw failure("wl_shm") }
        guard xdgWmBase != nil else { throw failure("xdg_wm_base") }

        // Window decorations come from libdecor: the compositor's own when it offers them, or a drawn frame otherwise.
        guard let decorator = makeDecorator() else { throw failure("libdecor") }
        self.decorator = decorator

        // The compositor pings the client; a client that does not pong is disconnected.
        if let base = xdgWmBase {
            let ping = ListenerStorage(xdg_wm_base_listener(ping: { _, base, serial in
                xdg_wm_base_pong(base, serial)
            }))
            pingListener = ping
            xdg_wm_base_add_listener(base, ping.pointer, nil)
        }
    }

    /// Sends pending requests and waits until the compositor has processed them and answered (a synchronous roundtrip).
    public func roundtrip() {
        _ = wl_display_roundtrip(display)
        dispatchDecorations()
    }

    /// Dispatches libdecor's pending events without blocking. Call it wherever the Wayland events are dispatched.
    public func dispatchDecorations() {
        guard let decorator else { return }
        _ = libdecor_dispatch(decorator, 0)
    }

    deinit {
        if let decorator { libdecor_unref(decorator) }
        wl_display_disconnect(display)
    }

    private func makeDecorator() -> OpaquePointer? {
        var interface = libdecor_interface()
        interface.error = { _, _, message in
            let text = message.map { String(cString: $0) } ?? "unknown error"
            let bytes = Array("libdecor: \(text)\n".utf8)
            _ = bytes.withUnsafeBytes { write(2, $0.baseAddress, $0.count) }
        }
        let storage = ListenerStorage(interface)
        decoratorListener = storage
        return libdecor_new(display, storage.pointer)
    }

    private func failure(_ name: String) -> WaylandError {
        wl_display_disconnect(display)
        return .missingGlobal(name)
    }

    private func handleGlobal(name: UInt32, interface: String, advertised: UInt32) {
        guard let supported = Self.supported[interface], let registry else { return }
        let version = min(advertised, supported)
        switch interface {
        case "wl_compositor":
            compositor = bind(registry, name, adiga_iface_wl_compositor(), version)
        case "wl_shm":
            shm = bind(registry, name, adiga_iface_wl_shm(), version)
        case "wl_subcompositor":
            subcompositor = bind(registry, name, adiga_iface_wl_subcompositor(), version)
        case "xdg_wm_base":
            xdgWmBase = bind(registry, name, adiga_iface_xdg_wm_base(), version)
        case "wl_seat":
            seat = bind(registry, name, adiga_iface_wl_seat(), version)
            if let seat { attachSeatListener(seat) }
        case "wl_data_device_manager":
            dataDeviceManager = bind(registry, name, adiga_iface_wl_data_device_manager(), version)
        case "wp_viewporter":
            viewporter = bind(registry, name, adiga_iface_wp_viewporter(), version)
        case "wp_fractional_scale_manager_v1":
            fractionalScaleManager = bind(registry, name, adiga_iface_wp_fractional_scale_manager_v1(), version)
        case "wp_cursor_shape_manager_v1":
            cursorShapeManager = bind(registry, name, adiga_iface_wp_cursor_shape_manager_v1(), version)
        case "zwp_text_input_manager_v3":
            textInputManager = bind(registry, name, adiga_iface_zwp_text_input_manager_v3(), version)
        default:
            return
        }
    }

    /// Listens to the seat so its capabilities (pointer, keyboard, touch) are known. The seat sends them right after
    /// the bind, so the listener must be attached at bind time (E17-S1-T5).
    private func attachSeatListener(_ seat: OpaquePointer) {
        let storage = ListenerStorage(wl_seat_listener(
            capabilities: { data, _, capabilities in
                guard let data else { return }
                let connection = Unmanaged<WaylandConnection>.fromOpaque(data).takeUnretainedValue()
                connection.seatCapabilities = capabilities
                connection.onSeatCapabilities?(capabilities)
            },
            // libwayland aborts when an event arrives with a NULL listener, so the seat name gets a no-op handler.
            name: { _, _, _ in }))
        seatListener = storage
        wl_seat_add_listener(seat, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
    }

    /// Binds one global. `interface` must be the address of the libwayland or generated descriptor, which stays valid for
    /// the life of the program. libwayland keeps this pointer in the proxy.
    private func bind(
        _ registry: OpaquePointer, _ name: UInt32, _ interface: UnsafePointer<wl_interface>?, _ version: UInt32
    ) -> OpaquePointer? {
        guard let interface else { return nil }
        let raw: UnsafeMutableRawPointer? = wl_registry_bind(registry, name, interface, version)
        guard let object = OpaquePointer(raw) else { return nil }
        boundVersions[String(cString: interface.pointee.name)] = version
        return object
    }
}
#endif
