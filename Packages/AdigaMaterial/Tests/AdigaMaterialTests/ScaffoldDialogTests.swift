import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

/// Counts how often each dialog callback ran.
@MainActor
private final class Calls {
    var action = 0
    var dismissed = 0
}

@MainActor
@Suite struct ScaffoldDialogTests {
    @Test func appBarShowsItsTitleAndActions() {
        let tester = WidgetTester(AppBar("Inbox", actions: [Text("Search")]))
        #expect(tester.find(text: "Inbox").count == 1)
        #expect(tester.find(text: "Search").count == 1)
    }

    @Test func appBarTitleIsDrawnOnSurface() throws {
        let tester = WidgetTester(AppBar("Inbox"))
        let title = try #require(tester.find(text: "Inbox").first)
        let text = try #require(title.widget as? Text)
        #expect(text.style?.color == ColorScheme.light.onSurface)
    }

    @Test func appBarBackgroundModifierColoursTheBarItself() throws {
        let tester = WidgetTester(AppBar("Inbox").background(Colors.blue))
        let box = try #require(tester.find(ColoredBox.self).first)
        #expect((box.widget as? ColoredBox)?.color == Colors.blue)
    }

    @Test func appBarForegroundColourIsUsedForTheTitle() throws {
        let tester = WidgetTester(AppBar("Inbox", backgroundColor: Colors.blue, foregroundColor: Colors.white))
        let title = try #require(tester.find(text: "Inbox").first)
        #expect((title.widget as? Text)?.style?.color == Colors.white)
    }

    @Test func scaffoldShowsTheBarAndTheBody() {
        let tester = WidgetTester(Scaffold(appBar: AppBar("Home"), body: Text("Body")))
        #expect(tester.find(text: "Home").count == 1)
        #expect(tester.find(text: "Body").count == 1)
    }

    @Test func dialogShowsItsTitleMessageAndActions() {
        let tester = WidgetTester(Dialog(
            title: "Delete?", message: "This cannot be undone.",
            actions: [DialogAction("Cancel"), DialogAction("Delete")]))
        #expect(tester.find(text: "Delete?").count == 1)
        #expect(tester.find(text: "This cannot be undone.").count == 1)
        #expect(tester.find(text: "Cancel").count == 1)
        #expect(tester.find(text: "Delete").count == 1)
    }

    @Test func pressingAnActionRunsItAndDismissesTheDialog() throws {
        let calls = Calls()
        let tester = WidgetTester(Dialog(
            title: "Delete?", message: "Sure?",
            actions: [DialogAction("Delete", onPressed: { calls.action += 1 })],
            onDismiss: { calls.dismissed += 1 }))
        let delete = try #require(tester.find(text: "Delete").first)
        #expect(tester.tap(delete))
        #expect(calls.action == 1)
        #expect(calls.dismissed == 1)
    }

    @Test func showingAndRemovingADialogThroughTheOverlay() {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Text("App")))
        #expect(tester.find(text: "Hello").isEmpty)

        let entry = controller.showDialog(title: "Hello", message: "Shown above the app")
        tester.pump()
        #expect(tester.find(text: "Hello").count == 1)
        #expect(tester.find(text: "App").count == 1)

        entry.remove()
        tester.pump()
        #expect(tester.find(text: "Hello").isEmpty)
    }

    @Test func anActionInTheOverlayDialogClosesIt() throws {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Text("App")))
        controller.showDialog(title: "Leave?", message: "Unsaved changes", actions: [DialogAction("OK")])
        tester.pump()
        let ok = try #require(tester.find(text: "OK").first)
        #expect(tester.tap(ok))
        tester.pump()
        #expect(tester.find(text: "Leave?").isEmpty)
        #expect(controller.entries.isEmpty)
    }
}
