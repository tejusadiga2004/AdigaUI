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

/// The suites run only when asked for with `ADIGA_SCRIPTED_INPUT=1`, on a wlroots compositor that supports the virtual
/// keyboard protocol (headless or nested sway). Without the variable, `WAYLAND_DISPLAY` unset falls back to the default
/// socket, which can be a desktop such as GNOME; `wtype` cannot type there.
///
/// Run them with `swift test --no-parallel`. They depend on keyboard focus, and any other window that maps at the same
/// time takes it, so parallel runs fail.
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

#if os(Linux)
/// Pumps a connection until `done` or about `seconds` pass (file-level, for the clipboard suite below).
private func pumpUntil(_ connection: WaylandConnection, seconds: Double, _ done: () -> Bool) {
    let deadline = Date().addingTimeInterval(seconds)
    while !done(), Date() < deadline {
        connection.roundtrip()
        usleep(20_000)
    }
}

/// Serves a connection's events on a background thread for a fixed time. The reader blocks on the pipe while the
/// writer must answer the compositor's `send` event, so the two cannot share one thread.
private final class ServeBox: @unchecked Sendable {
    let connection: WaylandConnection
    let finished = DispatchSemaphore(value: 0)
    init(_ connection: WaylandConnection) { self.connection = connection }
}

@Suite("Clipboard text conversion across clients (E17-S4)",
       .serialized,
       .enabled(if: scriptedInputEnabled()))
struct WaylandClipboardConversionTests {
    /// A writer client (B) sets `text`; a reader client (A) reads the selection through the pipe. The writer gets keyboard
    /// focus and an input serial from a key that `wtype` types first.
    @MainActor
    private func roundTrip(_ text: String) throws -> String? {
        let reader = try WaylandConnection()
        reader.roundtrip()
        let readerClipboard = try WaylandClipboard(connection: reader)

        let writer = try WaylandConnection()
        let writerClipboard = try WaylandClipboard(connection: writer)
        let window = try WaylandWindow(connection: writer, title: "clipboard writer", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: writer, window: window)
        surface.present(Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 200, count: 64 * 48 * 4)))
        pumpUntil(writer, seconds: 1) { surface.committedFrames > 0 }

        let wtype = Process()
        wtype.executableURL = URL(fileURLWithPath: ["/usr/bin/wtype", "/usr/local/bin/wtype"].first {
            FileManager.default.isExecutableFile(atPath: $0)
        }!)
        wtype.arguments = ["-s", "1500", "x"]
        try wtype.run()
        pumpUntil(writer, seconds: 2) { writer.seatCapabilities & WaylandKeyboard.keyboardCapability != 0 }
        let keyboard = try WaylandKeyboard(connection: writer)
        pumpUntil(writer, seconds: 4) { writer.lastInputSerial != 0 }
        wtype.waitUntilExit()

        writerClipboard.setString(text)
        // The compositor sends the selection to the client with keyboard focus, and the reader has none. A window of the
        // reader's maps and takes focus, which delivers the selection to it.
        let readerWindow = try WaylandWindow(connection: reader, title: "clipboard reader", width: 64, height: 48)
        let readerSurface = WaylandShmSurface(connection: reader, window: readerWindow)
        readerSurface.present(Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 120, count: 64 * 48 * 4)))
        pumpUntil(reader, seconds: 2) { readerSurface.committedFrames > 0 }
        pumpUntil(reader, seconds: 1) { false }

        let serve = ServeBox(writer)
        Thread {
            let deadline = Date().addingTimeInterval(3)
            while Date() < deadline {
                serve.connection.roundtrip()
                usleep(10_000)
            }
            serve.finished.signal()
        }.start()
        let read = readerClipboard.string()
        serve.finished.wait()
        // Keep the writer's objects alive until the read is done.
        withExtendedLifetime((keyboard, window, surface, writerClipboard, readerWindow, readerSurface)) {}
        return read
    }

    @Test @MainActor func utf8AndNewlinesSurviveTheTrip() throws {
        let text = "héllo, 世界 ✓\nsecond line"
        #expect(try roundTrip(text) == text)
    }

    @Test @MainActor func emptyTextIsReadAsEmpty() throws {
        #expect(try roundTrip("") == "")
    }
}
#endif
