import Adiga
@testable import AdigaCupertino
import AdigaTesting
import Foundation
import Testing

/// Compares what `app` paints with `Goldens/<name>.rgba` beside this file. Regenerate with `ADIGA_UPDATE_GOLDENS=1`.
@MainActor
private func assertGolden(
    _ app: any Widget, _ name: String, width: Int = 280, height: Int = 160, file: String = #filePath
) {
    let tester = WidgetTester(app, width: width, height: height)
    guard let frame = tester.pump() else {
        Issue.record("No frame for '\(name)'")
        return
    }
    let directory = URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Goldens").path
    do {
        switch try Golden.check(frame, name: name, directory: directory, tolerance: GoldenTolerance()) {
        case .matched, .updated:
            break
        case .missing(let actual):
            Issue.record("No golden for '\(name)' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
        case .mismatched(let expected, let actual, let ratio):
            Issue.record("Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ.")
        }
    } catch {
        Issue.record("Golden check for '\(name)' threw: \(error)")
    }
}

/// The widget under a light or dark Cupertino theme, on the theme's background.
@MainActor
private func themed(_ dark: Bool, _ content: any Widget) -> any Widget {
    let theme = dark ? CupertinoTheme.dark() : CupertinoTheme()
    return CupertinoTheme.system(
        dark ? .dark : .light,
        child: ColoredBox(color: theme.background, child: Padding(padding: .all(12), child: content)))
}

@MainActor
@Suite("Cupertino goldens (P8-6)")
struct CupertinoGoldenTests {
    @Test(arguments: [false, true]) func buttons(dark: Bool) {
        assertGolden(
            themed(dark, Column(mainAxisSize: .min, children: [
                CupertinoButton("Plain", style: .plain, onPressed: {}),
                SizedBox(height: 8),
                CupertinoButton("Filled", style: .filled, onPressed: {}),
                SizedBox(height: 8),
                CupertinoButton("Disabled", style: .filled),
            ])),
            dark ? "cupertino_buttons_dark" : "cupertino_buttons_light", height: 190)
    }

    @Test(arguments: [false, true]) func switches(dark: Bool) {
        assertGolden(
            themed(dark, Column(mainAxisSize: .min, children: [
                CupertinoSwitch(value: true, onChanged: { _ in }),
                SizedBox(height: 8),
                CupertinoSwitch(value: false, onChanged: { _ in }),
            ])),
            dark ? "cupertino_switches_dark" : "cupertino_switches_light", width: 120, height: 100)
    }

    @Test(arguments: [false, true]) func navigationBar(dark: Bool) {
        assertGolden(
            themed(dark, CupertinoNavigationBar("Settings", leading: Text("Back"), trailing: Text("Edit"))),
            dark ? "cupertino_navbar_dark" : "cupertino_navbar_light", width: 300, height: 80)
    }

    @Test(arguments: [false, true]) func dialog(dark: Bool) {
        let controller = OverlayController()
        let theme = dark ? CupertinoTheme.dark() : CupertinoTheme()
        let tester = WidgetTester(
            CupertinoTheme.system(
                dark ? .dark : .light,
                child: Overlay(controller: controller, child: ColoredBox(color: theme.background))),
            width: 320, height: 240)
        controller.showCupertinoDialog(
            title: "Delete?", message: "This cannot be undone.",
            actions: [CupertinoDialogAction("Cancel"), CupertinoDialogAction("Delete", isDestructive: true)])
        guard let frame = tester.pump() else { return }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Goldens").path
        let name = dark ? "cupertino_dialog_dark" : "cupertino_dialog_light"
        let result = try? Golden.check(frame, name: name, directory: directory)
        #expect(result == .matched || result == .updated, "\(String(describing: result))")
    }
}
