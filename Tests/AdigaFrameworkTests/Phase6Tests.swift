import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@MainActor
private final class ShiftProbe {
    var toggle: (@MainActor () -> Void)?
}

/// Moves a hover region sideways when `toggle` runs, with no pointer movement.
private struct Shifter: ComponentWidget {
    var key: Key?
    let probe: ShiftProbe
    let onEnter: @MainActor () -> Void
    let onExit: @MainActor () -> Void
    @State var shifted = false

    func initState(context: any BuildContext) {
        probe.toggle = { shifted.toggle() }
    }

    func build(context: any BuildContext) -> any Widget {
        Padding(
            padding: EdgeInsets(top: 0, left: shifted ? 100 : 0, bottom: 0, right: 0),
            child: MouseRegion(
                onEnter: onEnter, onExit: onExit,
                child: SizedBox(width: 50, height: 50, child: ColoredBox(color: Color(value: 0xFFFF_0000)))))
    }
}

@Suite("Phase 6: theme, media query, semantics, hover")
@MainActor
struct Phase6Tests {
    @Test func aLightThemeDefaultsToDarkTextOnLightSurfaces() {
        let theme = Theme(accent: Color(value: 0xFF00_00FF))
        #expect(theme.brightness == .light)
        #expect(theme.surface == Color(value: 0xFFFF_FFFF))
        #expect(theme.textTheme.body.color == theme.onSurface)
        #expect(theme.textTheme.headline.fontSize == 28)
        #expect(theme.textTheme.label.weight == .medium)
    }

    @Test func aDarkThemeSwapsTheDefaults() {
        let theme = Theme(accent: Color(value: 0xFF00_00FF), brightness: .dark)
        #expect(theme.onSurface == Color(value: 0xFFFF_FFFF))
        #expect(theme.background == Color(value: 0xFF12_1212))
        #expect(theme.textTheme.title.color == theme.onSurface)
    }

    @Test func explicitThemeValuesWinOverTheDefaults() {
        let red = Color(value: 0xFFFF_0000)
        let theme = Theme(accent: red, background: red, error: red)
        #expect(theme.background == red)
        #expect(theme.error == red)
    }

    @Test func themeNotifiesDependentsWhenATextStyleChanges() {
        let a = Theme(accent: .black)
        var other = a
        #expect(!other.updateShouldNotify(a))
        other.textTheme.body.fontSize = 18
        #expect(other.updateShouldNotify(a))
        var darker = a
        darker.surface = .black
        #expect(darker.updateShouldNotify(a))
    }

    @Test func mediaQueryHasDefaultsForInsetsAndTextScale() {
        let data = MediaQueryData(size: Size(width: 100, height: 100), devicePixelRatio: 2, isDarkMode: true)
        #expect(data.safeAreaInsets == .zero)
        #expect(data.textScaleFactor == 1)
        #expect(data.platformBrightness == .dark)
        var insets = data
        insets.safeAreaInsets = .all(20)
        #expect(insets != data)
    }

    @Test func semanticsCarryRolesValuesAndToggledState() {
        let app = Column(children: [
            Semantics(
                label: "Wi-Fi", role: .toggle, toggled: true,
                child: SizedBox(width: 100, height: 20, child: ColoredBox(color: .black))),
            Semantics(
                label: "Volume", role: .slider, value: "50%",
                child: SizedBox(width: 100, height: 20, child: ColoredBox(color: .black))),
            SizedBox(width: 100, height: 20, child: ColoredBox(color: .black))
                .accessibilityToggle(false, role: .checkbox, label: "Agree"),
        ])
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        let nodes = runtime.semanticsTree?.children ?? []
        #expect(nodes.count == 3)
        #expect(nodes[0].role == .toggle)
        #expect(nodes[0].isToggled == true)
        #expect(nodes[1].role == .slider)
        #expect(nodes[1].value == "50%")
        #expect(nodes[1].isToggled == nil)
        #expect(nodes[2].role == .checkbox)
        #expect(nodes[2].isToggled == false)
        runtime.stop()
    }

    @Test func hoverIsCheckedAgainWhenContentMovesUnderAStillPointer() {
        var entered = 0
        var exited = 0
        let probe = ShiftProbe()
        let app = Shifter(probe: probe, onEnter: { entered += 1 }, onExit: { exited += 1 })
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 25, dy: 25)))
        #expect(entered == 1)
        probe.toggle?()
        _ = runtime.pumpFrame()
        #expect(exited == 1)
        probe.toggle?()
        _ = runtime.pumpFrame()
        #expect(entered == 2)
        runtime.stop()
    }
}

@MainActor
private final class MediaLog {
    var seen: [MediaQueryData] = []
}

private struct MediaReader: ComponentWidget {
    var key: Key?
    let log: MediaLog

    func build(context: any BuildContext) -> any Widget {
        if let data = context.mediaQuery { log.seen.append(data) }
        return SizedBox(width: 10, height: 10)
    }
}

@Suite("MediaQuery from the host (P7-9)")
@MainActor
struct HostMediaTests {
    @Test func hostSafeAreaAndTextScaleReachMediaQuery() {
        let info = SystemInfo(
            devicePixelRatio: 2, isDarkMode: true, locale: "en_US", safeAreaInsets: EdgeInsets(top: 24, left: 0, bottom: 0, right: 0),
            textScaleFactor: 1.5)
        let log = MediaLog()
        let runtime = runApp(
            MediaReader(log: log), host: HeadlessPlatform(systemInfo: info),
            surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        #expect(log.seen.last?.safeAreaInsets.top == 24)
        #expect(log.seen.last?.textScaleFactor == 1.5)
        #expect(log.seen.last?.platformBrightness == .dark)
        runtime.stop()
    }

    @Test func aResizeWithANewScaleUpdatesTheSizeAndRatio() {
        let log = MediaLog()
        let runtime = runApp(
            MediaReader(log: log), host: HeadlessPlatform(),
            surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        runtime.resize(width: 400, height: 200, scale: 2)
        _ = runtime.pumpFrame()
        #expect(log.seen.last?.devicePixelRatio == 2)
        #expect(log.seen.last?.size == Size(width: 200, height: 100))
        runtime.stop()
    }
}
