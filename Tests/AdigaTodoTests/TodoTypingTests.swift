import AdigaFoundation
import AdigaFramework
import AdigaPlatform
import AdigaTesting
import Testing

@testable import AdigaTodo

/// Typing into the todo field and pressing Add, driven through the runtime rather than OS input. It runs on every
/// platform, so the same check covers macOS and Windows.
@Suite @MainActor struct TodoTypingTests {
    @Test func typingAndAddingCreatesATodo() throws {
        let model = TodoModel()
        let app = TodoApp(model: model)
        let tester = WidgetTester(app, width: 360, height: 480)

        // A tap on the field gives it keyboard focus.
        let field = try #require(tester.find(TextField.self).first)
        #expect(tester.tap(field))

        for character in "Windows test" {
            let text = String(character)
            _ = tester.runtime.handleKeyEvent(KeyEvent(key: text, isDown: true, characters: text))
        }
        tester.pump()
        #expect(app.input.text == "Windows test")

        let add = try #require(tester.find(text: "Add").first)
        #expect(tester.tap(add))
        #expect(model.items.map(\.title) == ["Windows test"])
        #expect(app.input.text.isEmpty)
    }

    /// Tab moves focus from the field to the Add button, and Enter presses it (E13 keyboard activation).
    @Test func enterPressesTheFocusedAddButton() throws {
        let model = TodoModel()
        let app = TodoApp(model: model)
        let tester = WidgetTester(app, width: 360, height: 480)

        let field = try #require(tester.find(TextField.self).first)
        #expect(tester.tap(field))
        for character in "Keys only" {
            let text = String(character)
            _ = tester.runtime.handleKeyEvent(KeyEvent(key: text, isDown: true, characters: text))
        }
        let manager = try #require(tester.runtime.pipelineOwner.focusManager)
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)))
        #expect(manager.handleKey(KeyEvent(key: "Enter", isDown: true)))
        tester.pump()
        #expect(model.items.map(\.title) == ["Keys only"])
        #expect(app.input.text.isEmpty)
    }
    /// Space presses a focused button too (E17-S3-T2). Only the key name differs from the Enter test: the Wayland host
    /// sends "Space" for the space bar (WaylandKeyRules).
    @Test func spacePressesTheFocusedAddButton() throws {
        let model = TodoModel()
        let app = TodoApp(model: model)
        let tester = WidgetTester(app, width: 360, height: 480)

        let field = try #require(tester.find(TextField.self).first)
        #expect(tester.tap(field))
        for character in "Space only" {
            let text = String(character)
            _ = tester.runtime.handleKeyEvent(KeyEvent(key: text, isDown: true, characters: text))
        }
        let manager = try #require(tester.runtime.pipelineOwner.focusManager)
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)))
        #expect(manager.handleKey(KeyEvent(key: "Space", isDown: true)))
        tester.pump()
        #expect(model.items.map(\.title) == ["Space only"])
        #expect(app.input.text.isEmpty)
    }
}
