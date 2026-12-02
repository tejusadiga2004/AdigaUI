import Testing

@testable import AdigaFoundation

/// Spot checks against Flutter's `Colors` and `Swatches`, so a regenerated palette cannot drift silently.
struct ColorsTests {
    @Test func plainColorsMatchFlutter() {
        #expect(Colors.black54.value == 0x8A00_0000)
        #expect(Colors.white12.value == 0x1FFF_FFFF)
        #expect(Colors.transparent.value == 0x0000_0000)
    }

    @Test func baseColorsAreShade500() {
        #expect(Colors.red == Swatches.red.shade500)
        #expect(Colors.blue.value == 0xFF21_96F3)
        #expect(Colors.yellow.value == 0xFFFF_EB3B)
    }

    @Test func swatchShadesMatchFlutter() {
        #expect(Swatches.red.shade50.value == 0xFFFF_EBEE)
        #expect(Swatches.red.shade500.value == 0xFFF4_4336)
        #expect(Swatches.blueGrey.shade900.value == 0xFF26_3238)
    }

    @Test func accentColorsAreShade200() {
        #expect(Swatches.redAccent.shade100.value == 0xFFFF_8A80)
        #expect(Colors.redAccent == Swatches.redAccent.shade200)
        #expect(Swatches.deepOrangeAccent.shade700.value == 0xFFDD_2C00)
    }
}
