import Testing
#if os(macOS)
import CSkia

/// Proves the prebuilt Skia (ThirdParty/skia, JetBrains skia-pack m144) links and renders on macOS.
@Suite struct SkiaBinaryTests {
    @Test func prebuiltSkiaDrawsRectAndLeavesBackgroundWhite() {
        #expect(adiga_skia_probe_green(64, 64, 10, 10, 20, 20, 15, 15) == 0, "inside the red rect: green is 0")
        #expect(adiga_skia_probe_green(64, 64, 10, 10, 20, 20, 50, 50) == 255, "outside: white background")
    }

    @Test func probeRejectsOutOfRangePixel() {
        #expect(adiga_skia_probe_green(64, 64, 10, 10, 20, 20, 64, 0) == -1)
    }
}
#endif
