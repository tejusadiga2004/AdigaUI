#if os(Linux)
import AdigaPlatform
import AdigaWayland
import Testing

@Suite("Wayland text input rules")
struct WaylandTextInputRuleTests {
    @Test func aCommitBecomesATypedTextKeyEvent() {
        #expect(WaylandTextInputRules.commitEvent("あ") == KeyEvent(key: "", isDown: true, characters: "あ"))
        #expect(WaylandTextInputRules.commitEvent("") == nil)
    }

    @Test func aPreedit_endsCompositionWhenMissingOrEmpty() {
        #expect(WaylandTextInputRules.composition(preedit: nil) == nil)
        #expect(WaylandTextInputRules.composition(preedit: "") == nil)
        #expect(WaylandTextInputRules.composition(preedit: "かな") == "かな")
    }
}

@Suite("Wayland text input", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandTextInputLiveTests {
    @Test func createsTheTextInputWhenTheCompositorOffersTheProtocol() throws {
        let connection = try WaylandConnection()
        connection.roundtrip()
        guard connection.textInputManager != nil else { return }
        let input = try WaylandTextInput(connection: connection)
        input.setCursorRectangle(x: 0, y: 0, width: 1, height: 16)
        connection.roundtrip()
    }
}
#endif
