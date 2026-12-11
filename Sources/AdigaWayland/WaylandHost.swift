#if os(Linux)
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import CWayland
import Dispatch
#if canImport(Glibc)
import Glibc
#endif

/// Runs work on the main dispatch queue, the way the macOS host does. The main queue also runs the framework's main-actor
/// work, so one loop serves the app and the Wayland display (E17-S1-T16).
public final class WaylandDispatchRunLoop: RunLoop {
    public init() {}

    public func post(_ work: @escaping @Sendable () -> Void) {
        DispatchQueue.main.async(execute: work)
    }

    public func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        let nanoseconds = Int(WaylandRunLoop.nanoseconds(delay))
        DispatchQueue.main.asyncAfter(deadline: .now() + .nanoseconds(nanoseconds), execute: work)
    }
}

/// A `PlatformHost` for one Wayland window (E17-S1-T16). It owns its window, shared-memory surface and frame clock, and
/// turns the seat's input events for that window into `inputEvents`.
///
/// Several windows share one connection (E22-S1-T7). `openWindow` makes another window; the seat's input and the cursor
/// are shared, and each event goes to the window that has the focus. Run the app once, through the first host's `run()`.
/// That never returns: the process exits when the last window is closed.
///
/// Apps on Linux pass a host to `runApp(_:host:surface:backend:)` with `SoftwareBackend`.
public final class WaylandHost: PlatformHost, CursorSetting, AccessibilitySink, @unchecked Sendable {
    public let connection: WaylandConnection
    public let window: WaylandWindow
    /// The surface the app draws into. Pass it to `runApp`.
    public let surface: WaylandShmSurface
    private let shared: WaylandSharedInput
    /// The AT-SPI application for this window (E18-S2-T5). Each window is one application for a screen reader.
    private let accessibility: WaylandAccessibility
    private let frameClock: WaylandFrameClock
    /// Native surfaces beneath this window's own, one per `NativeWidget`.
    private let nativeSurfaces: WaylandNativeSurfaces
    private let continuation: AsyncStream<PlatformEvent>.Continuation

    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: RunLoop

    public var vsync: VsyncSource { frameClock }

    /// Read when accessed, so the scale, appearance and text size are current.
    public var systemInfo: SystemInfo { WaylandSystemInfo.current(scale: window.scale) }

    /// Creates the first window and the input objects the compositor offers. Missing input (no pointer, no keyboard, no
    /// text input) is not an error: the host simply sends no such events.
    public convenience init(config: WindowConfig) throws {
        let connection = try WaylandConnection()
        try self.init(connection: connection, shared: WaylandSharedInput(connection: connection), config: config)
    }

    /// Opens another window on the same connection. The compositor chooses its monitor and position.
    public func openWindow(config: WindowConfig) throws -> WaylandHost {
        try WaylandHost(connection: connection, shared: shared, config: config)
    }

    private init(connection: WaylandConnection, shared: WaylandSharedInput, config: WindowConfig) throws {
        let window = try WaylandWindow(
            connection: connection, title: config.title, width: config.width, height: config.height)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let loop = WaylandDispatchRunLoop()
        let (events, continuation) = AsyncStream<PlatformEvent>.makeStream()
        shared.register(surface: window.surface, window: window, continuation: continuation) { window.scale }

        // The runtime takes sizes in device pixels, so the logical size is converted at the window's scale.
        window.onSizeChange = { size in
            let scale = window.scale
            continuation.yield(.resized(
                width: WaylandScaleRules.pixelSize(logical: size.width, scale: scale),
                height: WaylandScaleRules.pixelSize(logical: size.height, scale: scale),
                scale: scale))
        }
        window.onScaleChange = { scale in
            guard let size = window.configuredSize else { return }
            continuation.yield(.resized(
                width: WaylandScaleRules.pixelSize(logical: size.width, scale: scale),
                height: WaylandScaleRules.pixelSize(logical: size.height, scale: scale),
                scale: scale))
        }
        window.onStatesChange = { states in
            continuation.yield(.lifecycleChanged(WaylandLifecycleRules.lifecycle(for: states)))
        }

        self.connection = connection
        self.window = window
        self.surface = surface
        self.shared = shared
        self.nativeSurfaces = WaylandNativeSurfaces(connection: connection, parent: window.surface)
        self.accessibility = WaylandAccessibility(applicationName: config.title)
        self.frameClock = WaylandFrameClock(connection: connection, window: window, runLoop: loop)
        self.runLoop = loop
        self.continuation = continuation
        self.inputEvents = events
    }

    /// The handler for a screen reader's press of a node (E18-S2-T6). Set by the runtime on the main thread.
    @MainActor
    public var onAccessibilityPress: (@MainActor (Int) -> Void)? {
        get { accessibility.onPress }
        set { accessibility.onPress = newValue }
    }

    /// Publishes the framework's accessibility tree to the screen reader. Nil clears it.
    @MainActor
    public func setAccessibilityTree(_ root: AccessibilityNode?) {
        accessibility.publish(root)
    }

    /// Shows `shape` on the pointer until the next call. Hover (`MouseRegion`) drives it through the runtime.
    @MainActor
    public func setCursor(_ shape: CursorShape) {
        shared.cursor?.set(shape)
    }

    /// Tells the input method where the caret is, in logical points within the window.
    public func setTextInputRect(_ rect: Rect) {
        shared.textInput?.setCursorRectangle(
            x: Int32(rect.left), y: Int32(rect.top),
            width: Int32(rect.right - rect.left), height: Int32(rect.bottom - rect.top))
    }

    /// Puts `surface` (a `wl_surface` of your own, made from `connection.compositor`) beneath the window's pixels and keys
    /// it by `id`, the id of the `NativeWidget` that places it. Returns false when the compositor has no
    /// `wl_subcompositor`. See `WaylandNativeSurfaces` for how input, clipping and commits work.
    ///
    /// Run the app with a transparent `background`, or the window's own pixels cover the surface.
    @discardableResult
    public func attachNativeSurface(_ surface: OpaquePointer, id: String, synchronized: Bool = false) -> Bool {
        nativeSurfaces.attach(surface, id: id, synchronized: synchronized)
    }

    /// Takes the native surface under `id` out of the window. The surface stays yours to destroy.
    public func detachNativeSurface(id: String) {
        nativeSurfaces.detach(id: id)
    }

    /// Switches a native surface between synchronized commits (its content changes with the window's frame) and
    /// independent ones.
    public func setNativeSurfaceSynchronized(_ synchronized: Bool, id: String) {
        nativeSurfaces.setSynchronized(synchronized, id: id)
    }

    /// Called with a native widget's rectangle in logical points each time it is placed, so its content can size its
    /// buffer (multiply by `window.scale` for device pixels).
    public var onNativeLayerPlaced: ((String, Rect) -> Void)? {
        get { nativeSurfaces.onPlaced }
        set { nativeSurfaces.onPlaced = newValue }
    }

    /// Places the native surfaces. The framework calls it once per frame, before the frame is presented. The compositor
    /// applies the positions at the window's commit, which presents that frame.
    public func setNativeLayers(_ layers: [NativeLayerDescriptor]) {
        nativeSurfaces.place(layers)
    }

    /// Runs the app on the main dispatch queue. Never returns: the process exits when the window is closed.
    public func run() -> Never {
        let source = DispatchSource.makeReadSource(
            fileDescriptor: wl_display_get_fd(connection.display), queue: .main)
        source.setEventHandler { [self] in
            pump()
        }
        source.resume()
        pump()
        dispatchMain()
    }

    /// Reads and dispatches the Wayland events that are ready, then flushes the requests the app made.
    private func pump() {
        let display = connection.display
        while wl_display_prepare_read(display) != 0 {
            _ = wl_display_dispatch_pending(display)
        }
        _ = wl_display_flush(display)

        // Read only when data is waiting. Reading an empty socket would block the main queue.
        var pending = pollfd(fd: wl_display_get_fd(display), events: Int16(POLLIN), revents: 0)
        if poll(&pending, 1, 0) > 0 {
            _ = wl_display_read_events(display)
        } else {
            wl_display_cancel_read(display)
        }
        _ = wl_display_dispatch_pending(display)
        connection.dispatchDecorations()
        _ = wl_display_flush(display)

        // The app ends when its last window closes. Each closed window first gets `.terminating`.
        if !shared.endClosedWindows() {
            exit(0)
        }
    }
}
#endif
