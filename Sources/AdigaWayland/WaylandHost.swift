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

/// A `PlatformHost` for one Wayland window (E17-S1-T16). It owns the connection, window, shared-memory surface, seat
/// input, text input and frame clock, and turns their events into `inputEvents`.
///
/// Run it with `run()`, which never returns. The app loop is the main dispatch queue: the Wayland display is a read
/// source on it. `run()` exits the process when the compositor asks the window to close, after it sends
/// `.lifecycleChanged(.terminating)`.
///
/// Apps on Linux pass this host to `runApp(_:host:surface:backend:)` with `SoftwareBackend`.
public final class WaylandHost: PlatformHost, CursorSetting, @unchecked Sendable {
    public let connection: WaylandConnection
    public let window: WaylandWindow
    /// The surface the app draws into. Pass it to `runApp`.
    public let surface: WaylandShmSurface
    private let pointer: WaylandPointer?
    /// The cursor shape for the pointer. Nil when the compositor has no cursor-shape protocol or the seat has no pointer.
    private let cursor: WaylandCursorCore?
    private let keyboard: WaylandKeyboard?
    private let textInput: WaylandTextInput?
    private let frameClock: WaylandFrameClock
    private let continuation: AsyncStream<PlatformEvent>.Continuation

    public let inputEvents: AsyncStream<PlatformEvent>
    public let runLoop: RunLoop

    public var vsync: VsyncSource { frameClock }

    /// Read when accessed, so the scale, appearance and text size are current.
    public var systemInfo: SystemInfo { WaylandSystemInfo.current(scale: window.scale) }

    /// Creates the window and the input objects the compositor offers. Missing input (no pointer, no keyboard, no text
    /// input) is not an error: the host simply sends no such events.
    public init(config: WindowConfig) throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(
            connection: connection, title: config.title, width: config.width, height: config.height)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let loop = WaylandDispatchRunLoop()
        let (events, continuation) = AsyncStream<PlatformEvent>.makeStream()
        let windowSurface = window.surface

        let pointer = try? WaylandPointer(connection: connection)
        let cursor = pointer.flatMap { try? WaylandCursorCore(connection: connection, pointer: $0, scale: { window.scale }) }
        // Entering this window sets the cursor again: another surface (a libdecor frame edge) may have left its own.
        pointer?.onEnter = { entered in
            guard entered == windowSurface else { return }
            cursor?.pointerEntered()
        }
        pointer?.onEvent = { focused, event in
            guard focused == windowSurface else { return }
            continuation.yield(event)
        }
        let keyboard = try? WaylandKeyboard(connection: connection)
        keyboard?.onEvent = { focused, event in
            guard focused == windowSurface else { return }
            continuation.yield(event)
        }
        let textInput = try? WaylandTextInput(connection: connection)
        textInput?.onEvent = { focused, event in
            guard focused == windowSurface else { return }
            continuation.yield(event)
        }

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
        self.pointer = pointer
        self.cursor = cursor
        self.keyboard = keyboard
        self.textInput = textInput
        self.frameClock = WaylandFrameClock(connection: connection, window: window, runLoop: loop)
        self.runLoop = loop
        self.continuation = continuation
        self.inputEvents = events
    }

    /// Shows `shape` on the pointer until the next call. Hover (`MouseRegion`) drives it through the runtime.
    @MainActor
    public func setCursor(_ shape: CursorShape) {
        cursor?.set(shape)
    }

    /// Tells the input method where the caret is, in logical points within the window.
    public func setTextInputRect(_ rect: Rect) {
        textInput?.setCursorRectangle(
            x: Int32(rect.left), y: Int32(rect.top),
            width: Int32(rect.right - rect.left), height: Int32(rect.bottom - rect.top))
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

        if window.isCloseRequested {
            continuation.yield(.lifecycleChanged(.terminating))
            continuation.finish()
            exit(0)
        }
    }
}
#endif
