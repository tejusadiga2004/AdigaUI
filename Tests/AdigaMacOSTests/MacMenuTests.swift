#if canImport(AppKit)
import AppKit
import AdigaMacOS
import Testing

@Suite("macOS menu bar (E11-S1-T10)")
@MainActor
struct MacMenuTests {
    @Test func mainMenuHasTheAppMenuAndTheEditMenu() {
        let menu = MacMenu.makeMainMenu()
        #expect(menu.items.count == 2)
        #expect(menu.items[1].submenu?.title == "Edit")
    }

    @Test func quitIsCommandQ() {
        let menu = MacMenu.makeMainMenu()
        let quit = menu.items[0].submenu?.items.first
        #expect(quit?.title == "Quit")
        #expect(quit?.keyEquivalent == "q")
        #expect(quit?.keyEquivalentModifierMask == .command)
    }

    @Test func editMenuHasTheStandardItems() {
        let menu = MacMenu.makeMainMenu()
        let titles = menu.items[1].submenu?.items.map(\.title) ?? []
        #expect(titles == ["Cut", "Copy", "Paste", "Select All"])
    }
}
#endif
