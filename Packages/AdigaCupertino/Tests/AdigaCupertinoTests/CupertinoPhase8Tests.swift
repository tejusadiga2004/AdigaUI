import Adiga
@testable import AdigaCupertino
import AdigaTesting
import Testing

@MainActor
private final class ThemeProbe {
    var theme: CupertinoTheme?
}

/// The fill colours of every `DecoratedBox` in the tree, in tree order.
@MainActor
private func fills(_ tester: WidgetTester) -> [Color] {
    tester.find(DecoratedBox.self).compactMap { ($0.widget as? DecoratedBox)?.color }
}

@MainActor
@Suite("Phase 8: Cupertino dark appearance")
struct Phase8CupertinoTests {
    @Test func theDarkThemeUsesTheDarkSystemColours() {
        let theme = CupertinoTheme.dark()
        #expect(theme.brightness == .dark)
        #expect(theme.primary == CupertinoColors.Dark.systemBlue)
        #expect(theme.background == CupertinoColors.Dark.background)
        #expect(theme.label == CupertinoColors.Dark.label)
        #expect(theme.body.color == CupertinoColors.Dark.label)
        #expect(theme.alertBackground == CupertinoColors.Dark.alertBackground)
        #expect(theme.destructive == CupertinoColors.Dark.systemRed)
    }

    @Test func withNoThemeTheSystemAppearanceDecides() {
        let probe = ThemeProbe()
        let data = MediaQueryData(size: Size(width: 100, height: 100), devicePixelRatio: 1, isDarkMode: true)
        _ = WidgetTester(MediaQuery(data: data, child: Builder { context in
            probe.theme = context.cupertinoTheme
            return Text("x")
        }))
        #expect(probe.theme?.brightness == .dark)
        #expect(probe.theme?.primary == CupertinoColors.Dark.systemBlue)
    }

    @Test func anExplicitThemeBeatsTheSystemAppearance() {
        let probe = ThemeProbe()
        let data = MediaQueryData(size: Size(width: 100, height: 100), devicePixelRatio: 1, isDarkMode: true)
        _ = WidgetTester(MediaQuery(data: data, child: CupertinoTheme(child: Builder { context in
            probe.theme = context.cupertinoTheme
            return Text("x")
        })))
        #expect(probe.theme?.brightness == .light)
    }

    @Test func aSwitchUsesTheThemeTracks() {
        let on = WidgetTester(CupertinoTheme.dark(child: CupertinoSwitch(value: true)))
        #expect(fills(on).contains(CupertinoColors.Dark.systemGreen))
        let off = WidgetTester(CupertinoTheme.dark(child: CupertinoSwitch(value: false)))
        #expect(fills(off).contains(CupertinoColors.Dark.switchOffTrack))
        let light = WidgetTester(CupertinoSwitch(value: false))
        #expect(fills(light).contains(CupertinoColors.switchOffTrack))
    }

    @Test func anAlertUsesTheThemeBackgroundAndRedForDestructiveActions() throws {
        let controller = OverlayController()
        let tester = WidgetTester(CupertinoTheme.dark(child: Overlay(controller: controller, child: Text("Screen"))))
        controller.showCupertinoDialog(
            title: "Delete?", message: "Gone for good.",
            actions: [CupertinoDialogAction("Delete", isDestructive: true), CupertinoDialogAction("Keep")])
        tester.pump()
        #expect(fills(tester).contains(CupertinoColors.Dark.alertBackground))
        let delete = try #require(tester.find(text: "Delete").first?.widget as? Text)
        #expect(delete.style?.color == CupertinoColors.Dark.systemRed)
        let keep = try #require(tester.find(text: "Keep").first?.widget as? Text)
        #expect(keep.style?.color == CupertinoColors.Dark.systemBlue)
    }

    @Test func aSwitchReportsItsRoleAndState() {
        let tester = WidgetTester(CupertinoSwitch(value: true))
        let node = tester.runtime.semanticsTree?.children.first
        #expect(node?.role == SemanticsRole.toggle)
        #expect(node?.isToggled == true)
    }
}
