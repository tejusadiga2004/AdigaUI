import Adiga
@testable import AdigaCupertino
import AdigaTesting
import Testing

/// Records the Cupertino theme that a widget read while it built.
@MainActor
private final class ThemeProbe {
    var theme: CupertinoTheme?
}

@MainActor
@Suite struct CupertinoThemeTests {
    @Test func defaultsAreTheLightSystemColours() {
        let theme = CupertinoTheme()
        #expect(theme.primary == CupertinoColors.systemBlue)
        #expect(theme.background == CupertinoColors.systemGroupedBackground)
        #expect(theme.body.fontSize == 17)
    }

    @Test func themeReachesDescendantsThroughContext() {
        let probe = ThemeProbe()
        let accent = Color(value: 0xFFFF_3B30)
        let tester = WidgetTester(CupertinoTheme(primary: accent, child: Builder { context in
            probe.theme = context.cupertinoTheme
            return Text("inside")
        }))
        #expect(probe.theme?.primary == accent)
        _ = tester
    }

    @Test func withNoThemeAboveTheDefaultsAreUsed() {
        let probe = ThemeProbe()
        let tester = WidgetTester(Builder { context in
            probe.theme = context.cupertinoTheme
            return Text("alone")
        })
        #expect(probe.theme?.primary == CupertinoColors.systemBlue)
        _ = tester
    }
}
