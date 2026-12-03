#if os(Linux)
import AdigaPlatform
import CWayland

/// Input method rules for Wayland (E17-S1-T10), kept apart so they can be tested without a compositor.
public enum WaylandTextInputRules {
    /// The key event for committed text, in the form the Windows host uses for typed text. Nil for empty text.
    public static func commitEvent(_ text: String) -> KeyEvent? {
        text.isEmpty ? nil : KeyEvent(key: "", isDown: true, characters: text)
    }

    /// The composition to show for a preedit. Nil when there is no preedit or it is empty, which ends composition.
    public static func composition(preedit: String?) -> String? {
        guard let preedit, !preedit.isEmpty else { return nil }
        return preedit
    }
}

/// Text input for a Wayland seat through `zwp_text_input_v3` (E17-S1-T10). It is created when the compositor has the
/// protocol. It turns the input method's preedit (composing text) and commits into `PlatformEvent` values.
///
/// Rules:
/// - Focus on a surface enables text input; leaving it disables input and ends any composition.
/// - The compositor applies its state on `done`. Preedit and commit are held until then, as the protocol requires.
/// - A commit ends the composition (`.composition(nil)`), then sends the committed text as a key event. A preedit that
///   arrives with the commit starts the next composition.
/// - The host sets the cursor rectangle (`setCursorRectangle`), so the candidate window sits by the caret.
///
/// Thread-confined: use it on the thread that owns the `WaylandConnection`.
public final class WaylandTextInput {
    private let connection: WaylandConnection
    private var input: OpaquePointer?
    /// libwayland keeps the listener pointer for the life of the text input object, so the storage lives here.
    private var listener: ListenerStorage<zwp_text_input_v3_listener>?
    private var focusedSurface: OpaquePointer?

    private var hasPendingPreedit = false
    private var pendingPreedit: String?
    private var pendingCommit: String?

    /// Receives composition and commit events with the surface that has focus. Called on the connection's thread.
    public var onEvent: ((OpaquePointer?, PlatformEvent) -> Void)?

    /// Creates the text input for the seat. Throws when the compositor has no `zwp_text_input_manager_v3` or no seat.
    public init(connection: WaylandConnection) throws {
        self.connection = connection
        guard let manager = connection.textInputManager, let seat = connection.seat else {
            throw WaylandError.missingGlobal("zwp_text_input_manager_v3 or wl_seat")
        }
        guard let input = zwp_text_input_manager_v3_get_text_input(manager, seat) else {
            throw WaylandError.missingGlobal("zwp_text_input_manager_v3_get_text_input")
        }
        self.input = input
        let storage = ListenerStorage(Self.makeListener())
        listener = storage
        zwp_text_input_v3_add_listener(input, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
    }

    deinit {
        if let input { zwp_text_input_v3_destroy(input) }
    }

    /// Sets the caret rectangle in surface coordinates (logical points) and applies it on the next commit.
    public func setCursorRectangle(x: Int32, y: Int32, width: Int32, height: Int32) {
        guard let input else { return }
        zwp_text_input_v3_set_cursor_rectangle(input, x, y, width, height)
        zwp_text_input_v3_commit(input)
        _ = wl_display_flush(connection.display)
    }

    private func emit(_ event: PlatformEvent) {
        onEvent?(focusedSurface, event)
    }

    private func handleEnter(surface: OpaquePointer?) {
        focusedSurface = surface
        guard let input else { return }
        zwp_text_input_v3_enable(input)
        zwp_text_input_v3_commit(input)
        _ = wl_display_flush(connection.display)
    }

    private func handleLeave() {
        guard let input else { return }
        zwp_text_input_v3_disable(input)
        zwp_text_input_v3_commit(input)
        _ = wl_display_flush(connection.display)
        // Leaving ends any composition the input method was showing.
        emit(.composition(nil))
        focusedSurface = nil
    }

    private func handlePreedit(text: String?) {
        hasPendingPreedit = true
        pendingPreedit = text
    }

    private func handleCommit(text: String?) {
        pendingCommit = text ?? ""
    }

    private func handleDone() {
        let commit = pendingCommit
        let preedit = hasPendingPreedit ? pendingPreedit : nil
        let sawPreedit = hasPendingPreedit
        hasPendingPreedit = false
        pendingPreedit = nil
        pendingCommit = nil

        if let commit {
            emit(.composition(nil))
            if let event = WaylandTextInputRules.commitEvent(commit) {
                emit(.key(event))
            }
        }
        if sawPreedit {
            emit(.composition(WaylandTextInputRules.composition(preedit: preedit)))
        }
    }

    private static func makeListener() -> zwp_text_input_v3_listener {
        zwp_text_input_v3_listener(
            enter: { data, _, surface in
                guard let data else { return }
                Unmanaged<WaylandTextInput>.fromOpaque(data).takeUnretainedValue().handleEnter(surface: surface)
            },
            leave: { data, _, _ in
                guard let data else { return }
                Unmanaged<WaylandTextInput>.fromOpaque(data).takeUnretainedValue().handleLeave()
            },
            preedit_string: { data, _, text, _, _ in
                guard let data else { return }
                let value = text.map { String(cString: $0) }
                Unmanaged<WaylandTextInput>.fromOpaque(data).takeUnretainedValue().handlePreedit(text: value)
            },
            commit_string: { data, _, text in
                guard let data else { return }
                let value = text.map { String(cString: $0) }
                Unmanaged<WaylandTextInput>.fromOpaque(data).takeUnretainedValue().handleCommit(text: value)
            },
            // Deleting text around the caret (for example a reconversion) is not supported yet.
            delete_surrounding_text: { _, _, _, _ in },
            done: { data, _, _ in
                guard let data else { return }
                Unmanaged<WaylandTextInput>.fromOpaque(data).takeUnretainedValue().handleDone()
            }
        )
    }
}
#endif
