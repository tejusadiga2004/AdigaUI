#if os(Linux)
import AdigaPlatform
import AdigaRenderer
import AdigaWayland
import Foundation
import Testing

/// True when `wtype` is installed. It types text through the virtual keyboard protocol, so it works on the headless
/// compositor, which has no input devices of its own (E17-S4-T3).
func wtypeAvailable() -> Bool {
    ["/usr/bin/wtype", "/usr/local/bin/wtype"].contains { FileManager.default.isExecutableFile(atPath: $0) }
}

/// The suite runs only when asked for with `ADIGA_SCRIPTED_INPUT=1`, on a wlroots compositor that supports the virtual
/// keyboard protocol (headless or nested sway). Without the variable, `WAYLAND_DISPLAY` unset falls back to the default
/// socket, which can be a desktop such as GNOME; `wtype` cannot type there.
func scriptedInputEnabled() -> Bool {
    ProcessInfo.processInfo.environment["ADIGA_SCRIPTED_INPUT"] == "1" && wtypeAvailable() && waylandCompositorAvailable()
}

/// Collects the key names a keyboard reports while its window has focus.
private final class KeyLog: @unchecked Sendable {
    var names: [String] = []
}

@Suite("Scripted input on a compositor (E17-S4-T3)",
       .serialized,
       .enabled(if: scriptedInputEnabled()))
struct WaylandScriptedInputTests {
    /// Pumps the connection until `done` is true or about `seconds` pass.
    private func pump(_ connection: WaylandConnection, seconds: Double, until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(seconds)
        while !done(), Date() < deadline {
            connection.roundtrip()
            usleep(20_000)
        }
    }

    @Test func aKeyTypedWithWtypeReachesTheFocusedWindow() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "scripted input", width: 200, height: 120)
        let log = KeyLog()
        let windowSurface = window.surface

        // The window gets keyboard focus only once it is mapped, so present a frame first.
        let surface = WaylandShmSurface(connection: connection, window: window)
        let pixels = [UInt8](repeating: 200, count: 64 * 48 * 4)
        surface.present(Framebuffer(width: 64, height: 48, pixels: pixels))
        pump(connection, seconds: 1) { surface.committedFrames > 0 }

        // Headless sway advertises a keyboard only while a virtual keyboard exists, and wtype creates one when it starts.
        // `-s 1500` makes it wait 1.5 s before it types, so the client can take the keyboard in time.
        let wtype = Process()
        wtype.executableURL = URL(fileURLWithPath: ["/usr/bin/wtype", "/usr/local/bin/wtype"].first {
            FileManager.default.isExecutableFile(atPath: $0)
        }!)
        wtype.arguments = ["-s", "1500", "a"]
        try wtype.run()
        defer { if wtype.isRunning { wtype.terminate() } }

        pump(connection, seconds: 2) { connection.seatCapabilities & WaylandKeyboard.keyboardCapability != 0 }
        let keyboard = try WaylandKeyboard(connection: connection)
        keyboard.onEvent = { focused, event in
            guard focused == windowSurface, case .key(let key) = event, key.isDown else { return }
            log.names.append(key.key)
        }

        pump(connection, seconds: 4) { log.names.contains("a") }
        wtype.waitUntilExit()
        #expect(wtype.terminationStatus == 0)
        #expect(log.names.contains("a"))
    }
}
#endif
