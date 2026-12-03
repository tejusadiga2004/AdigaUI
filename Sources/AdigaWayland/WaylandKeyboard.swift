#if os(Linux)
import AdigaPlatform
import CWayland
#if canImport(Glibc)
import Glibc
#endif

/// Key names and text for the Wayland keyboard (E17-S1-T6). The names match the Windows and macOS hosts.
public enum WaylandKeyRules {
    /// The name of a keysym that has no text, or nil for keysyms that use their keysym name.
    public static func name(forKeysym keysym: UInt32) -> String? {
        switch keysym {
        case 0xff08: "Backspace"
        case 0xff09, 0xfe20: "Tab"  // Tab, ISO_Left_Tab
        case 0xff0d, 0xff8d: "Enter"  // Return, KP_Enter
        case 0xff1b: "Escape"
        case 0x0020: "Space"
        case 0xff50: "Home"
        case 0xff51: "ArrowLeft"
        case 0xff52: "ArrowUp"
        case 0xff53: "ArrowRight"
        case 0xff54: "ArrowDown"
        case 0xff55: "PageUp"
        case 0xff56: "PageDown"
        case 0xff57: "End"
        case 0xffff: "Delete"
        case 0xffe1, 0xffe2: "Shift"  // Shift_L, Shift_R
        case 0xffe3, 0xffe4: "Control"  // Control_L, Control_R
        case 0xffe9, 0xffea: "Option"  // Alt_L, Alt_R
        case 0xffe5: "CapsLock"
        default: nil
        }
    }

    /// The text a key types, or nil when there is none. Control characters (Enter, Tab, Backspace, Escape) are not text.
    public static func typedText(_ utf8: String) -> String? {
        guard !utf8.isEmpty else { return nil }
        let hasControl = utf8.unicodeScalars.contains { $0.value < 0x20 || $0.value == 0x7f }
        return hasControl ? nil : utf8
    }
}

/// An xkb context, keymap and state. It turns evdev key codes into key names and text, and tracks modifiers (E17-S1-T6).
///
/// The keymap comes from the compositor as text (`wl_keyboard.keymap`), or from the default layout for tests.
public final class XKBTranslator {
    private let context: OpaquePointer
    private let keymap: OpaquePointer
    private let state: OpaquePointer

    private init(context: OpaquePointer, keymap: OpaquePointer, state: OpaquePointer) {
        self.context = context
        self.keymap = keymap
        self.state = state
    }

    deinit {
        xkb_state_unref(state)
        xkb_keymap_unref(keymap)
        xkb_context_unref(context)
    }

    /// Compiles a keymap from the text the compositor sent in XKB_V1 format. Nil when it does not compile.
    public static func make(keymapText: UnsafeRawBufferPointer) -> XKBTranslator? {
        guard let context = xkb_context_new(XKB_CONTEXT_NO_FLAGS) else { return nil }
        let text = keymapText.bindMemory(to: CChar.self)
        guard let base = text.baseAddress,
            let keymap = xkb_keymap_new_from_buffer(context, base, text.count, XKB_KEYMAP_FORMAT_TEXT_V1, XKB_KEYMAP_COMPILE_NO_FLAGS)
        else {
            xkb_context_unref(context)
            return nil
        }
        return finish(context: context, keymap: keymap)
    }

    /// The default layout from the environment (XKB_DEFAULT_*), used by tests.
    public static func makeDefault() -> XKBTranslator? {
        guard let context = xkb_context_new(XKB_CONTEXT_NO_FLAGS) else { return nil }
        guard let keymap = xkb_keymap_new_from_names(context, nil, XKB_KEYMAP_COMPILE_NO_FLAGS) else {
            xkb_context_unref(context)
            return nil
        }
        return finish(context: context, keymap: keymap)
    }

    private static func finish(context: OpaquePointer, keymap: OpaquePointer) -> XKBTranslator? {
        guard let state = xkb_state_new(keymap) else {
            xkb_keymap_unref(keymap)
            xkb_context_unref(context)
            return nil
        }
        return XKBTranslator(context: context, keymap: keymap, state: state)
    }

    /// Translates one key event. `evdevKey` is the Linux key code from `wl_keyboard.key`. Returns the key name and the
    /// text the key types on a press. Updates the modifier state after the lookup.
    public func translate(evdevKey: UInt32, pressed: Bool) -> (name: String, characters: String?) {
        // xkb key codes are evdev codes plus 8.
        let code = evdevKey + 8
        let keysym = xkb_state_key_get_one_sym(state, code)
        let name = WaylandKeyRules.name(forKeysym: keysym) ?? keysymName(keysym)
        let characters = pressed ? WaylandKeyRules.typedText(utf8(code)) : nil
        xkb_state_update_key(state, code, pressed ? XKB_KEY_DOWN : XKB_KEY_UP)
        return (name, characters)
    }

    /// Sets the modifier and layout state from `wl_keyboard.modifiers`.
    public func updateModifiers(depressed: UInt32, latched: UInt32, locked: UInt32, group: UInt32) {
        _ = xkb_state_update_mask(state, depressed, latched, locked, 0, 0, group)
    }

    private func utf8(_ code: UInt32) -> String {
        var buffer = [CChar](repeating: 0, count: 32)
        let length = xkb_state_key_get_utf8(state, code, &buffer, buffer.count)
        guard length > 0 else { return "" }
        return String(cString: buffer)
    }

    private func keysymName(_ keysym: UInt32) -> String {
        var buffer = [CChar](repeating: 0, count: 64)
        _ = xkb_keysym_get_name(keysym, &buffer, buffer.count)
        return String(cString: buffer)
    }
}

/// Keyboard input for a Wayland seat (E17-S1-T6). It is created when the seat has a keyboard. It sends each key press
/// and release as `PlatformEvent.key`, with the text the key types on a press.
///
/// Rules:
/// - Each event carries the surface that has keyboard focus (`onEvent`'s first argument).
/// - The compositor does not send key repeats. Repeat is not done yet (see the plan's gaps).
/// - Keys that arrive before the keymap are dropped, because they cannot be named.
///
/// Thread-confined: use it on the thread that owns the `WaylandConnection`.
public final class WaylandKeyboard {
    /// `WL_SEAT_CAPABILITY_KEYBOARD`.
    public static let keyboardCapability: UInt32 = 2

    private let connection: WaylandConnection
    private var keyboard: OpaquePointer?
    /// libwayland keeps the listener pointer for the life of the keyboard object, so the storage lives here.
    private var listener: ListenerStorage<wl_keyboard_listener>?
    private var translator: XKBTranslator?
    private var focusedSurface: OpaquePointer?

    /// Receives each key event with the surface that has keyboard focus. Called on the connection's thread.
    public var onEvent: ((OpaquePointer?, PlatformEvent) -> Void)?

    /// Gets the keyboard from the seat. Throws when the seat has no keyboard capability yet.
    public init(connection: WaylandConnection) throws {
        self.connection = connection
        guard connection.seatCapabilities & Self.keyboardCapability != 0, let seat = connection.seat else {
            throw WaylandError.missingGlobal("wl_seat keyboard")
        }
        guard let keyboard = wl_seat_get_keyboard(seat) else {
            throw WaylandError.missingGlobal("wl_seat_get_keyboard")
        }
        self.keyboard = keyboard
        let storage = ListenerStorage(Self.makeListener())
        listener = storage
        wl_keyboard_add_listener(keyboard, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
    }

    deinit {
        guard let keyboard else { return }
        // `wl_keyboard.release` exists from version 3. Older seats only have the local destroy.
        if wl_proxy_get_version(keyboard) >= 3 {
            wl_keyboard_release(keyboard)
        } else {
            wl_proxy_destroy(keyboard)
        }
    }

    private func handleKeymap(format: UInt32, fd: Int32, size: UInt32) {
        defer { close(fd) }
        guard format == WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1.rawValue, size > 0 else { return }
        guard let mapped = mmap(nil, Int(size), PROT_READ, MAP_PRIVATE, fd, 0),
            mapped != UnsafeMutableRawPointer(bitPattern: -1)
        else { return }
        defer { munmap(mapped, Int(size)) }
        translator = XKBTranslator.make(keymapText: UnsafeRawBufferPointer(start: mapped, count: Int(size)))
    }

    private func handleKey(serial: UInt32, evdevKey: UInt32, pressed: Bool) {
        if pressed { connection.lastInputSerial = serial }
        guard let translator else { return }
        let result = translator.translate(evdevKey: evdevKey, pressed: pressed)
        let event = KeyEvent(key: result.name, isDown: pressed, characters: result.characters)
        onEvent?(focusedSurface, .key(event))
    }

    private static func makeListener() -> wl_keyboard_listener {
        wl_keyboard_listener(
            keymap: { data, _, format, fd, size in
                guard let data else { return }
                Unmanaged<WaylandKeyboard>.fromOpaque(data).takeUnretainedValue().handleKeymap(format: format, fd: fd, size: size)
            },
            enter: { data, _, _, surface, _ in
                guard let data else { return }
                Unmanaged<WaylandKeyboard>.fromOpaque(data).takeUnretainedValue().focusedSurface = surface
            },
            leave: { data, _, _, _ in
                guard let data else { return }
                Unmanaged<WaylandKeyboard>.fromOpaque(data).takeUnretainedValue().focusedSurface = nil
            },
            key: { data, _, serial, _, key, state in
                guard let data else { return }
                let pressed = state == WL_KEYBOARD_KEY_STATE_PRESSED.rawValue
                Unmanaged<WaylandKeyboard>.fromOpaque(data).takeUnretainedValue()
                    .handleKey(serial: serial, evdevKey: key, pressed: pressed)
            },
            modifiers: { data, _, _, depressed, latched, locked, group in
                guard let data else { return }
                Unmanaged<WaylandKeyboard>.fromOpaque(data).takeUnretainedValue().translator?
                    .updateModifiers(depressed: depressed, latched: latched, locked: locked, group: group)
            },
            // Sent by the compositor from version 4. Repeat is not done here yet, so the rate is not used.
            repeat_info: { _, _, _, _ in }
        )
    }
}
#endif
