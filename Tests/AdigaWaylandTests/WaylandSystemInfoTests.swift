#if os(Linux)
import AdigaPlatform
import AdigaWayland
import Testing

@Suite("Wayland system info parsing")
struct WaylandSystemInfoParsingTests {
    @Test func darkModeComesFromThePreferDarkValue() {
        #expect(WaylandSystemInfo.isDarkMode(colorScheme: "'prefer-dark'\n"))
        #expect(!WaylandSystemInfo.isDarkMode(colorScheme: "'prefer-light'\n"))
        #expect(!WaylandSystemInfo.isDarkMode(colorScheme: "'default'\n"))
        #expect(!WaylandSystemInfo.isDarkMode(colorScheme: nil))
    }

    @Test func textScaleIsParsedAndFallsBackToOne() {
        #expect(WaylandSystemInfo.textScale(output: "1.25\n") == 1.25)
        #expect(WaylandSystemInfo.textScale(output: "1.0\n") == 1)
        #expect(WaylandSystemInfo.textScale(output: "0\n") == 1)
        #expect(WaylandSystemInfo.textScale(output: "not a number") == 1)
        #expect(WaylandSystemInfo.textScale(output: nil) == 1)
    }

    @Test func localeComesFromTheEnvironmentInBCP47Form() {
        #expect(WaylandSystemInfo.locale(environment: ["LANG": "en_US.UTF-8"]) == "en-US")
        #expect(WaylandSystemInfo.locale(environment: ["LANG": "de_DE.UTF-8@euro"]) == "de-DE")
        // LC_ALL wins over LANG.
        #expect(WaylandSystemInfo.locale(environment: ["LC_ALL": "fr_FR.UTF-8", "LANG": "en_US.UTF-8"]) == "fr-FR")
        #expect(WaylandSystemInfo.locale(environment: ["LANG": "C"]) == "en-US")
        #expect(WaylandSystemInfo.locale(environment: [:]) == "en-US")
    }
}

@Suite("Wayland system info reading")
struct WaylandSystemInfoReadingTests {
    @Test func currentCarriesTheScaleAndAValidTextScale() {
        let info = WaylandSystemInfo.current(scale: 1.5, environment: ["LANG": "en_US.UTF-8"])
        #expect(info.devicePixelRatio == 1.5)
        #expect(info.locale == "en-US")
        #expect(info.textScaleFactor > 0)
    }

    @Test func darkModeMatchesWhatTheDesktopReports() {
        // A live check of the glue: the flag is the parse of the desktop's own answer.
        let info = WaylandSystemInfo.current(scale: 1, environment: ["LANG": "en_US.UTF-8"])
        let expected = WaylandSystemInfo.isDarkMode(colorScheme: WaylandSystemInfo.gsetting("color-scheme"))
        #expect(info.isDarkMode == expected)
    }
}
#endif
