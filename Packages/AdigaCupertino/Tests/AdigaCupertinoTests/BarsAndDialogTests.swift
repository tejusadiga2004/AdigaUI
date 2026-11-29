import Adiga
@testable import AdigaCupertino
import AdigaTesting
import Testing

/// Records what an alert's buttons did.
@MainActor
private final class AlertCalls {
    var action = 0
    var dismissed = 0
}

@MainActor
@Suite struct BarsAndDialogTests {
    @Test func navigationBarShowsItsTitleAndSides() {
        let tester = WidgetTester(CupertinoNavigationBar(
            "Settings", leading: Text("Back"), trailing: Text("Done")))
        #expect(tester.find(text: "Settings").count == 1)
        #expect(tester.find(text: "Back").count == 1)
        #expect(tester.find(text: "Done").count == 1)
    }

    @Test func navigationBarTitleIsSemiboldInTheLabelColour() throws {
        let tester = WidgetTester(CupertinoNavigationBar("Settings"))
        let title = try #require(tester.find(text: "Settings").first)
        let text = try #require(title.widget as? Text)
        #expect(text.style?.weight == .semibold)
        #expect(text.style?.color == CupertinoColors.labelColor)
    }

    @Test func alertShowsItsTitleMessageAndActions() {
        let tester = WidgetTester(CupertinoDialog(
            title: "Delete Photo?", message: "This cannot be undone.",
            actions: [CupertinoDialogAction("Cancel"), CupertinoDialogAction("Delete", isDestructive: true)]))
        #expect(tester.find(text: "Delete Photo?").count == 1)
        #expect(tester.find(text: "This cannot be undone.").count == 1)
        #expect(tester.find(text: "Cancel").count == 1)
        #expect(tester.find(text: "Delete").count == 1)
    }

    @Test func aDestructiveActionIsDrawnInRed() throws {
        let tester = WidgetTester(CupertinoDialog(
            title: "Delete?", message: "Sure?",
            actions: [CupertinoDialogAction("Delete", isDestructive: true)]))
        let label = try #require(tester.find(text: "Delete").first)
        let text = try #require(label.widget as? Text)
        #expect(text.style?.color == CupertinoColors.systemRed)
    }

    @Test func pressingAnActionRunsItAndDismissesTheAlert() throws {
        let calls = AlertCalls()
        let tester = WidgetTester(CupertinoDialog(
            title: "Delete?", message: "Sure?",
            actions: [CupertinoDialogAction("Delete", isDestructive: true, onPressed: { calls.action += 1 })],
            onDismiss: { calls.dismissed += 1 }))
        let delete = try #require(tester.find(text: "Delete").first)
        #expect(tester.tap(delete))
        #expect(calls.action == 1)
        #expect(calls.dismissed == 1)
    }

    @Test func showingAndRemovingAnAlertThroughTheOverlay() {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Text("App")))
        let entry = controller.showCupertinoDialog(title: "Notice", message: "Saved")
        tester.pump()
        #expect(tester.find(text: "Notice").count == 1)
        #expect(tester.find(text: "App").count == 1)

        entry.remove()
        tester.pump()
        #expect(tester.find(text: "Notice").isEmpty)
    }
}
