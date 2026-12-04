#if os(Linux)
import AdigaPlatform
import CWayland

/// The seat's input and the cursor, shared by every window of one connection (E22-S1-T7). Each event goes to the window
/// whose surface has the focus, so one pointer, keyboard and text input serve all windows.
final class WaylandSharedInput {
    /// One open window: its event stream, its scale, and the window itself (so a close request can be seen).
    struct Route {
        let window: WaylandWindow
        let continuation: AsyncStream<PlatformEvent>.Continuation
        let scale: () -> Double
    }

    let pointer: WaylandPointer?
    let keyboard: WaylandKeyboard?
    let textInput: WaylandTextInput?
    let cursor: WaylandCursorCore?
    private var routes: [OpaquePointer: Route] = [:]
    /// The surface the pointer entered last, whether or not it is one of ours (libdecor draws frame edges on its own).
    private var enteredSurface: OpaquePointer?

    init(connection: WaylandConnection) {
        let pointer = try? WaylandPointer(connection: connection)
        let keyboard = try? WaylandKeyboard(connection: connection)
        let textInput = try? WaylandTextInput(connection: connection)
        let cursor = pointer.flatMap { try? WaylandCursorCore(connection: connection, pointer: $0) }
        self.pointer = pointer
        self.keyboard = keyboard
        self.textInput = textInput
        self.cursor = cursor

        // The cursor is drawn at the scale of the window under the pointer.
        cursor?.scale = { [weak self] in self?.enteredWindowScale() ?? 1 }
        pointer?.onEnter = { [weak self] entered in self?.pointerEntered(entered) }
        pointer?.onEvent = { [weak self] focused, event in self?.deliver(focused, event) }
        keyboard?.onEvent = { [weak self] focused, event in self?.deliver(focused, event) }
        textInput?.onEvent = { [weak self] focused, event in self?.deliver(focused, event) }
    }

    /// Sends the events of `surface` to `continuation`, from now on.
    func register(surface: OpaquePointer, window: WaylandWindow, continuation: AsyncStream<PlatformEvent>.Continuation, scale: @escaping () -> Double) {
        routes[surface] = Route(window: window, continuation: continuation, scale: scale)
    }

    /// Ends the routes of the windows whose close was requested, and reports whether any window is still open.
    func endClosedWindows() -> Bool {
        for (surface, route) in routes where route.window.isCloseRequested {
            route.window.close()
            route.continuation.yield(.lifecycleChanged(.terminating))
            route.continuation.finish()
            routes[surface] = nil
        }
        return !routes.isEmpty
    }

    private func deliver(_ focused: OpaquePointer?, _ event: PlatformEvent) {
        guard let focused, let route = routes[focused] else { return }
        route.continuation.yield(event)
    }

    private func pointerEntered(_ surface: OpaquePointer?) {
        enteredSurface = surface
        guard let surface, routes[surface] != nil else { return }
        cursor?.pointerEntered()
    }

    private func enteredWindowScale() -> Double {
        guard let enteredSurface, let route = routes[enteredSurface] else { return 1 }
        return route.scale()
    }
}
#endif
