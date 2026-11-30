#if os(Windows)
import Testing

@testable import AdigaWin32

@Suite("Win32 text input (E16-S1-T5)") struct Win32TextInputTests {
    @Test func printableCharactersAreText() {
        var rules = TextInputRules()
        #expect(rules.text(forCharacterUnit: 0x61) == "a")
        #expect(rules.text(forCharacterUnit: 0x00E9) == "é")
        #expect(rules.text(forCharacterUnit: 0x20) == " ")
    }

    @Test func controlCharactersAreNotText() {
        var rules = TextInputRules()
        // Enter, Backspace, Tab, Escape and Delete reach the app as named keys.
        for unit: UInt16 in [0x0D, 0x08, 0x09, 0x1B, 0x7F] {
            #expect(rules.text(forCharacterUnit: unit) == nil)
        }
    }

    @Test func aSurrogatePairIsOneCharacter() {
        var rules = TextInputRules()
        // U+1F600 (grinning face) is 0xD83D 0xDE00 in UTF-16.
        #expect(rules.text(forCharacterUnit: 0xD83D) == nil)
        #expect(rules.text(forCharacterUnit: 0xDE00) == "😀")
    }

    @Test func aLoneLowSurrogateIsNotText() {
        var rules = TextInputRules()
        #expect(rules.text(forCharacterUnit: 0xDE00) == nil)
    }
    @Test func committedInputMethodTextIsKept() {
        // Japanese text from an input method is kept as it is.
        #expect(TextInputRules.text(fromUTF16: Array("日本語".utf16)) == "日本語")
    }

    @Test func committedTextDropsControlCharacters() {
        let withBreak: [UInt16] = [0x61, 0x0D, 0x0A, 0x62]  // a, CR, LF, b
        #expect(TextInputRules.text(fromUTF16: withBreak) == "ab")
        #expect(TextInputRules.text(fromUTF16: [0x0D, 0x0A]) == nil)
        #expect(TextInputRules.text(fromUTF16: []) == nil)
    }
}
#endif
