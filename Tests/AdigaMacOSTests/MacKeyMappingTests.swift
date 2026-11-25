import AdigaMacOS
import Testing

@Suite("macOS key mapping (E11-S1-T6)")
struct MacKeyMappingTests {
    @Test func namedKeysMapToTheirNames() {
        #expect(MacKeyMapping.name(forKeyCode: 0x24) == "Enter")
        #expect(MacKeyMapping.name(forKeyCode: 0x30) == "Tab")
        #expect(MacKeyMapping.name(forKeyCode: 0x31) == "Space")
        #expect(MacKeyMapping.name(forKeyCode: 0x33) == "Backspace")
        #expect(MacKeyMapping.name(forKeyCode: 0x35) == "Escape")
        #expect(MacKeyMapping.name(forKeyCode: 0x75) == "Delete")
    }

    @Test func arrowKeysMapToTheirNames() {
        #expect(MacKeyMapping.name(forKeyCode: 0x7B) == "ArrowLeft")
        #expect(MacKeyMapping.name(forKeyCode: 0x7C) == "ArrowRight")
        #expect(MacKeyMapping.name(forKeyCode: 0x7D) == "ArrowDown")
        #expect(MacKeyMapping.name(forKeyCode: 0x7E) == "ArrowUp")
    }

    @Test func leftAndRightModifiersShareAName() {
        #expect(MacKeyMapping.name(forKeyCode: 0x38) == "Shift")
        #expect(MacKeyMapping.name(forKeyCode: 0x3C) == "Shift")
        #expect(MacKeyMapping.name(forKeyCode: 0x3B) == "Control")
        #expect(MacKeyMapping.name(forKeyCode: 0x3E) == "Control")
        #expect(MacKeyMapping.name(forKeyCode: 0x3A) == "Option")
        #expect(MacKeyMapping.name(forKeyCode: 0x3D) == "Option")
        #expect(MacKeyMapping.name(forKeyCode: 0x37) == "Command")
        #expect(MacKeyMapping.name(forKeyCode: 0x36) == "Command")
    }

    @Test func printableKeysHaveNoName() {
        // Key code 0x00 is "A" on the ANSI layout. The embedder sends its characters instead.
        #expect(MacKeyMapping.name(forKeyCode: 0x00) == nil)
        #expect(MacKeyMapping.name(forKeyCode: 0x0C) == nil)
    }

    @Test func everyModifierCodeIsAModifier() {
        for code: UInt16 in [0x37, 0x36, 0x38, 0x3C, 0x39, 0x3A, 0x3D, 0x3B, 0x3E, 0x3F] {
            #expect(MacKeyMapping.isModifier(keyCode: code))
        }
    }

    @Test func namedNonModifierKeysAreNotModifiers() {
        #expect(!MacKeyMapping.isModifier(keyCode: 0x24))
        #expect(!MacKeyMapping.isModifier(keyCode: 0x7B))
        #expect(!MacKeyMapping.isModifier(keyCode: 0x00))
    }
}
