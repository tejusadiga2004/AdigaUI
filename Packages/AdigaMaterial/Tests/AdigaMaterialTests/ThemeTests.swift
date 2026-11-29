import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

/// Records what a widget read from the theme while it built.
@MainActor
private final class ThemeProbe {
    var colors: ColorScheme?
    var typography: Typography?
}

@MainActor
@Suite struct ThemeTests {
    @Test func lightAndDarkBaselinesUseTheMaterialPrimaryColours() {
        #expect(ColorScheme.light.primary == Color(value: 0xFF67_50A4))
        #expect(ColorScheme.dark.primary == Color(value: 0xFFD0_BCFF))
        #expect(ColorScheme.light.primary != ColorScheme.dark.primary)
        #expect(ColorScheme.baseline(isDark: true) == .dark)
        #expect(ColorScheme.baseline(isDark: false) == .light)
    }

    @Test func typeScaleFollowsTheMaterialSizesAndWeights() {
        let scale = Typography.standard
        #expect(scale.displayLarge.fontSize == 57)
        #expect(scale.headlineSmall.fontSize == 24)
        #expect(scale.bodyMedium.fontSize == 14)
        #expect(scale.labelLarge.fontSize == 14)
        #expect(scale.labelLarge.weight == .medium)
        #expect(scale.bodyLarge.weight == .normal)
    }

    @Test func themeReachesDescendantsThroughContext() {
        let probe = ThemeProbe()
        let tester = WidgetTester(MaterialTheme(colorScheme: .dark, typography: .standard, child: Builder { context in
            probe.colors = context.materialColors
            probe.typography = context.materialTypography
            return Text("inside")
        }))
        #expect(probe.colors == .dark)
        #expect(probe.typography == .standard)
        _ = tester
    }

    @Test func withNoThemeAboveTheLightBaselineIsUsed() {
        let probe = ThemeProbe()
        let tester = WidgetTester(Builder { context in
            probe.colors = context.materialColors
            probe.typography = context.materialTypography
            return Text("alone")
        })
        #expect(probe.colors == .light)
        #expect(probe.typography == .standard)
        _ = tester
    }
}
