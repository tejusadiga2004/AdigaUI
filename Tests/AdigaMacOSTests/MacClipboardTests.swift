#if canImport(AppKit)
import AppKit
import AdigaMacOS
import Testing

@Suite("macOS clipboard (E11-S1-T8)")
@MainActor
struct MacClipboardTests {
    @Test func setThenReadRoundTripsOnAPrivatePasteboard() {
        // A private pasteboard, so the test never touches the user's clipboard.
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("adiga.test.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let clipboard = MacClipboard(pasteboard: pasteboard)

        #expect(clipboard.string() == nil)
        clipboard.setString("héllo")
        #expect(clipboard.string() == "héllo")
        clipboard.setString("second")
        #expect(clipboard.string() == "second")
    }
}
#endif
