#if os(Linux)
import AdigaWayland
import Foundation
import Testing

/// The clipboard is shared with the whole session, so these tests run one at a time.
@Suite("Wayland clipboard", .enabled(if: waylandCompositorAvailable()), .serialized)
@MainActor
struct WaylandClipboardTests {
    /// The GTK peer in scripts/wayland. The path is resolved through symlinks, so the test finds it both in the repo and
    /// from the scratch harness that links the test directory.
    private static let peerScript: String = {
        let file = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath()
        return file.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("scripts/wayland/clipboard_peer.py").path
    }()

    /// Starts a GTK client that reads the clipboard and prints it.
    private func startPeerPaste(seconds: Int) throws -> (Process, Pipe) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [Self.peerScript, "paste", String(seconds)]
        let output = Pipe()
        process.standardOutput = output
        try process.run()
        return (process, output)
    }

    /// Dispatches Wayland events for `seconds`, so requests to this app (a foreign client pasting our text) are served.
    private func pump(_ connection: WaylandConnection, seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            connection.roundtrip()
        }
    }

    /// Both cross-client tests are disabled. The compositor takes a selection only when it comes with the serial of a
    /// real input event, and this session cannot make one: there is no virtual input device (`/dev/uinput` is root-only)
    /// and the GTK helper never gets input. Without a selection from a real copy, a read test proves nothing (both sides
    /// read empty), and a write test fails. Run `scripts/wayland/clipboard_peer.py` by hand after a real key press in
    /// the app to check these paths. See the E17 plan, S1-T8.
    @Test(.disabled("needs real input for the compositor to accept a selection; see E17 plan S1-T8"))
    func readsWhatAnotherClientCopied() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        let clipboard = try WaylandClipboard(connection: connection)

        // The GTK peer reads the same selection we do. Both should see the same text.
        let (process, output) = try startPeerPaste(seconds: 4)
        pump(connection, seconds: 1.5)
        let ours = clipboard.string() ?? ""
        process.waitUntilExit()
        let theirs = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(ours == theirs)
    }

    @Test(.disabled("needs real input for the compositor to accept a selection; see E17 plan S1-T8"))
    func aForeignClientReadsTheTextTheAppSet() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        let clipboard = try WaylandClipboard(connection: connection)

        clipboard.setString("adiga to a foreign client")
        let (process, output) = try startPeerPaste(seconds: 4)
        pump(connection, seconds: 2.5)
        process.waitUntilExit()
        let theirs = String(decoding: output.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        #expect(theirs == "adiga to a foreign client")
    }

    @Test func returnsTheTextTheAppSetWithoutWaitingForTheCompositor() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        let clipboard = try WaylandClipboard(connection: connection)

        clipboard.setString("adiga clipboard test")
        #expect(clipboard.string() == "adiga clipboard test")
    }

    @Test func aSecondSetReplacesTheFirst() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        let clipboard = try WaylandClipboard(connection: connection)

        clipboard.setString("first")
        clipboard.setString("second")
        #expect(clipboard.string() == "second")
    }

    @Test func emptyTextIsStoredAsEmptyNotAsNothing() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        let clipboard = try WaylandClipboard(connection: connection)

        clipboard.setString("")
        #expect(clipboard.string() == "")
    }
}
#endif
