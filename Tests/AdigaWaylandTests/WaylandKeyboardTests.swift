#if os(Linux)
import AdigaPlatform
import AdigaWayland
import Testing

@Suite("Wayland key names")
struct WaylandKeyRuleTests {
    @Test func namesNamedKeysLikeTheOtherHosts() {
        #expect(WaylandKeyRules.name(forKeysym: 0xff0d) == "Enter")
        #expect(WaylandKeyRules.name(forKeysym: 0xff1b) == "Escape")
        #expect(WaylandKeyRules.name(forKeysym: 0xff51) == "ArrowLeft")
        #expect(WaylandKeyRules.name(forKeysym: 0xffe1) == "Shift")
        #expect(WaylandKeyRules.name(forKeysym: 0xffe9) == "Option")
        #expect(WaylandKeyRules.name(forKeysym: 0x0061) == nil)  // a letter uses its keysym name
    }

    @Test func controlCharactersAreNotText() {
        #expect(WaylandKeyRules.typedText("\r") == nil)
        #expect(WaylandKeyRules.typedText("\t") == nil)
        #expect(WaylandKeyRules.typedText("\u{8}") == nil)
        #expect(WaylandKeyRules.typedText("") == nil)
        #expect(WaylandKeyRules.typedText("é") == "é")
        #expect(WaylandKeyRules.typedText(" ") == " ")
    }
}

@Suite("XKB translator")
struct XKBTranslatorTests {
    // evdev key codes from linux/input-event-codes.h
    private let keyA: UInt32 = 30
    private let keyEnter: UInt32 = 28
    private let keyLeftShift: UInt32 = 42
    private let keySpace: UInt32 = 57

    @Test func typesLetterAndReportsItsName() throws {
        let translator = try #require(XKBTranslator.makeDefault())
        let press = translator.translate(evdevKey: keyA, pressed: true)
        #expect(press.characters == "a")
        let release = translator.translate(evdevKey: keyA, pressed: false)
        #expect(release.characters == nil)
        #expect(release.name == press.name)
    }

    @Test func enterHasANameAndNoText() throws {
        let translator = try #require(XKBTranslator.makeDefault())
        let press = translator.translate(evdevKey: keyEnter, pressed: true)
        #expect(press.name == "Enter")
        #expect(press.characters == nil)
    }

    @Test func spaceTypesASpace() throws {
        let translator = try #require(XKBTranslator.makeDefault())
        let press = translator.translate(evdevKey: keySpace, pressed: true)
        #expect(press.name == "Space")
        #expect(press.characters == " ")
    }

    @Test func shiftChangesTheTypedLetter() throws {
        let translator = try #require(XKBTranslator.makeDefault())
        let shift = translator.translate(evdevKey: keyLeftShift, pressed: true)
        #expect(shift.name == "Shift")
        #expect(shift.characters == nil)
        let letter = translator.translate(evdevKey: keyA, pressed: true)
        #expect(letter.characters == "A")
    }

    @Test func modifierMaskFromTheCompositorIsApplied() throws {
        // Mod Shift is bit 0 in the default keymap.
        let translator = try #require(XKBTranslator.makeDefault())
        translator.updateModifiers(depressed: 1, latched: 0, locked: 0, group: 0)
        let letter = translator.translate(evdevKey: keyA, pressed: true)
        #expect(letter.characters == "A")
        translator.updateModifiers(depressed: 0, latched: 0, locked: 0, group: 0)
        let plain = translator.translate(evdevKey: keyA, pressed: true)
        #expect(plain.characters == "a")
    }
}
#endif
