import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@Suite("Hover (E13-S1-T4)")
@MainActor
struct HoverTests {
    private let red = Color(value: 0xFFFF_0000)

    @Test func enterFiresOnceAndExitFiresWhenThePointerLeaves() {
        var entered = 0
        var exited = 0
        let region = MouseRegion(
            onEnter: { entered += 1 }, onExit: { exited += 1 },
            child: SizedBox(width: 100, height: 100, child: ColoredBox(color: red)))
        let runtime = runApp(
            region, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 50, dy: 50)))
        #expect(entered == 1)
        // Moving within the region does not repeat the enter.
        runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 60, dy: 60)))
        #expect(entered == 1)
        // A point off the surface is outside every region.
        runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 250, dy: 50)))
        #expect(exited == 1)
        runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 50, dy: 50)))
        #expect(entered == 2)
        runtime.handlePointerEvent(PointerEvent(phase: .exit, position: Offset(dx: 0, dy: 0)))
        #expect(exited == 2)
        runtime.stop()
    }
}

@Suite("Focus and shortcuts (E13-S3)")
@MainActor
struct FocusTests {
    @Test func keysGoOnlyToTheFocusedNode() {
        let manager = FocusManager()
        let node = FocusNode()
        let other = FocusNode()
        node.manager = manager
        other.manager = manager
        var seen: [String] = []
        node.onKey = {
            seen.append($0.key)
            return true
        }
        #expect(manager.handleKey(KeyEvent(key: "a", isDown: true)) == false)
        node.requestFocus()
        #expect(node.hasFocus)
        #expect(manager.handleKey(KeyEvent(key: "a", isDown: true)) == true)
        other.requestFocus()
        #expect(!node.hasFocus)
        #expect(manager.handleKey(KeyEvent(key: "b", isDown: true)) == false)
        #expect(seen == ["a"])
    }

    @Test func releasesAreNeverUsed() {
        let manager = FocusManager()
        let node = FocusNode()
        node.manager = manager
        var seen = 0
        node.onKey = { _ in
            seen += 1
            return true
        }
        node.requestFocus()
        #expect(manager.handleKey(KeyEvent(key: "a", isDown: false)) == false)
        #expect(seen == 0)
    }

    @Test func aShortcutNeedsItsModifierHeld() {
        let manager = FocusManager()
        let node = FocusNode()
        node.manager = manager
        var saved = 0
        node.shortcuts = [Shortcut(key: "s", modifiers: [Shortcut.command]) { saved += 1 }]
        node.requestFocus()

        // Without Command, the letter is not a shortcut.
        #expect(manager.handleKey(KeyEvent(key: "s", isDown: true)) == false)
        #expect(saved == 0)

        // Hold Command, then press S: the shortcut runs.
        #expect(manager.handleKey(KeyEvent(key: "Command", isDown: true)) == false)
        #expect(manager.handleKey(KeyEvent(key: "s", isDown: true)) == true)
        #expect(saved == 1)

        // Release Command: S alone does nothing again.
        #expect(manager.handleKey(KeyEvent(key: "Command", isDown: false)) == false)
        #expect(manager.handleKey(KeyEvent(key: "s", isDown: true)) == false)
        #expect(saved == 1)
    }

    @Test func aHandlerThatUsesTheKeyStopsTheShortcut() {
        let manager = FocusManager()
        let node = FocusNode()
        node.manager = manager
        var shortcutRan = 0
        node.onKey = { $0.key == "Escape" }
        node.shortcuts = [Shortcut(key: "Escape") { shortcutRan += 1 }]
        node.requestFocus()
        #expect(manager.handleKey(KeyEvent(key: "Escape", isDown: true)) == true)
        #expect(shortcutRan == 0)
    }

    @Test func focusChangesNotifyTheNodes() {
        let manager = FocusManager()
        let node = FocusNode()
        node.manager = manager
        var notified = 0
        _ = node.addListener { notified += 1 }
        node.requestFocus()
        node.unfocus()
        #expect(notified == 2)
    }

    @Test func tabMovesFocusThroughRegisteredNodesAndWraps() {
        let manager = FocusManager()
        let first = FocusNode()
        let second = FocusNode()
        let third = FocusNode()
        for node in [first, second, third] {
            node.manager = manager
            manager.register(node)
        }
        // With nothing focused, Tab takes the first node.
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(first.hasFocus)
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(second.hasFocus)
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(third.hasFocus)
        // Past the last node, Tab wraps to the first.
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(first.hasFocus)
    }

    @Test func shiftTabMovesBackward() {
        let manager = FocusManager()
        let first = FocusNode()
        let second = FocusNode()
        for node in [first, second] {
            node.manager = manager
            manager.register(node)
        }
        second.requestFocus()
        _ = manager.handleKey(KeyEvent(key: "Shift", isDown: true))
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(first.hasFocus)
        _ = manager.handleKey(KeyEvent(key: "Shift", isDown: false))
    }

    @Test func aNodeThatUsesTabKeepsIt() {
        let manager = FocusManager()
        let first = FocusNode()
        let second = FocusNode()
        for node in [first, second] {
            node.manager = manager
            manager.register(node)
        }
        first.onKey = { $0.key == "Tab" }
        first.requestFocus()
        #expect(manager.handleKey(KeyEvent(key: "Tab", isDown: true)) == true)
        #expect(first.hasFocus)
    }

    @Test func aTapOnAFocusWidgetGivesItFocus() {
        let node = FocusNode()
        let runtime = runApp(
            Focus(node: node, child: SizedBox(width: 50, height: 50)),
            host: HeadlessPlatform(), surface: HeadlessSurface(width: 50, height: 50), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        #expect(!node.hasFocus)
        runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 10, dy: 10)))
        runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 10, dy: 10)))
        #expect(node.hasFocus)
        runtime.stop()
    }

    @Test func aFocusWidgetAttachesItsNodeWhenMounted() {
        let node = FocusNode()
        var seen: [String] = []
        node.onKey = {
            seen.append($0.key)
            return true
        }
        let runtime = runApp(
            Focus(node: node, child: SizedBox(width: 10, height: 10)),
            host: HeadlessPlatform(), surface: HeadlessSurface(width: 50, height: 50), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        node.requestFocus()
        #expect(node.hasFocus)
        #expect(runtime.handleKeyEvent(KeyEvent(key: "x", isDown: true)))
        #expect(seen == ["x"])
        runtime.stop()
    }

    // MARK: Window-level shortcuts

    private func shortcutRuntime(_ child: any Widget) -> AppRuntime {
        let runtime = runApp(
            child, host: HeadlessPlatform(), surface: HeadlessSurface(width: 50, height: 50), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    @Test func aWindowShortcutRunsWithoutFocus() {
        var count = 0
        let runtime = shortcutRuntime(
            SizedBox(width: 10, height: 10).keyboardShortcut("Enter") { count += 1 })
        #expect(runtime.handleKeyEvent(KeyEvent(key: "Enter", isDown: true)))
        #expect(count == 1)
        #expect(!runtime.handleKeyEvent(KeyEvent(key: "q", isDown: true)))
        runtime.stop()
    }

    @Test func theKeyboardKeyEnumUsesTheNamesTheHostsReport() {
        #expect(KeyboardKey.enter.rawValue == "Enter")
        #expect(KeyboardKey.pageUp.rawValue == "PageUp")
        #expect(KeyboardKey.arrowLeft.rawValue == "ArrowLeft")
        #expect(Set(KeyboardKey.allCases.map(\.rawValue)).count == KeyboardKey.allCases.count)
        var count = 0
        let runtime = shortcutRuntime(
            SizedBox(width: 10, height: 10).keyboardShortcut(.enter) { count += 1 })
        _ = runtime.handleKeyEvent(KeyEvent(key: "Enter", isDown: true))
        #expect(count == 1)
        runtime.stop()
    }

    @Test func aWindowShortcutNeedsItsModifiersAndIgnoresReleases() {
        var count = 0
        let runtime = shortcutRuntime(
            SizedBox(width: 10, height: 10).keyboardShortcut("s", modifiers: [Shortcut.command]) { count += 1 })
        _ = runtime.handleKeyEvent(KeyEvent(key: "s", isDown: true))
        #expect(count == 0)
        _ = runtime.handleKeyEvent(KeyEvent(key: Shortcut.command, isDown: true))
        _ = runtime.handleKeyEvent(KeyEvent(key: "S", isDown: true))
        #expect(count == 1)
        _ = runtime.handleKeyEvent(KeyEvent(key: "s", isDown: false))
        #expect(count == 1)
        runtime.stop()
    }

    @Test func theFocusedNodeGetsTheKeyBeforeAWindowShortcut() {
        let node = FocusNode()
        var fieldKeys = 0
        var shortcutRuns = 0
        node.onKey = { _ in fieldKeys += 1; return true }
        let runtime = shortcutRuntime(
            Focus(node: node, child: SizedBox(width: 10, height: 10))
                .keyboardShortcut("Enter") { shortcutRuns += 1 })
        node.requestFocus()
        _ = runtime.handleKeyEvent(KeyEvent(key: "Enter", isDown: true))
        #expect(fieldKeys == 1)
        #expect(shortcutRuns == 0)
        runtime.stop()
    }

    @Test func aWindowShortcutStopsWhenItsWidgetLeavesTheTree() {
        final class Hider { var hide: (@MainActor () -> Void)? }
        struct Host: ComponentWidget {
            let hider: Hider
            let onKey: @MainActor () -> Void
            @State var shown = true
            func build(context: any BuildContext) -> any Widget {
                hider.hide = { [self] in shown = false }
                return shown
                    ? SizedBox(width: 10, height: 10).keyboardShortcut("Enter", action: onKey)
                    : SizedBox(width: 10, height: 10)
            }
        }
        var count = 0
        let hider = Hider()
        let runtime = shortcutRuntime(Host(hider: hider, onKey: { count += 1 }))
        _ = runtime.handleKeyEvent(KeyEvent(key: "Enter", isDown: true))
        #expect(count == 1)

        hider.hide?()
        _ = runtime.pumpFrame()
        #expect(!runtime.handleKeyEvent(KeyEvent(key: "Enter", isDown: true)))
        #expect(count == 1)
        runtime.stop()
    }
}
