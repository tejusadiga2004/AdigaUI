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
}
