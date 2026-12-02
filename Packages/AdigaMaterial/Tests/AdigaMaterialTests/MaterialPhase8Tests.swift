import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

@MainActor
private final class Log {
    var value: Double?
    var index: Int?
}

/// Moves the pointer onto a point, then runs `frames` frames.
@MainActor
private func hover(_ tester: WidgetTester, at point: Offset, frames: Int) {
    _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .hover, position: point))
    for _ in 0..<frames { tester.pump() }
}

/// Moves the pointer out of the window, then runs `frames` frames.
@MainActor
private func leave(_ tester: WidgetTester, frames: Int) {
    _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .exit, position: Offset(dx: -1, dy: -1)))
    for _ in 0..<frames { tester.pump() }
}

@MainActor
@Suite("Phase 8: Material")
struct Phase8MaterialTests {
    // MARK: Slider tap (P8-4)

    @Test func tappingTheTrackSetsTheValueWhereItLanded() {
        let log = Log()
        let tester = WidgetTester(MaterialSlider(value: 0.2, width: 200, onChanged: { log.value = $0 }))
        let point = Offset(dx: 150, dy: 20)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: point))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: point))
        tester.pump()
        #expect(abs((log.value ?? -1) - 0.75) < 0.0001)
    }

    @Test func aTapOutsideTheRangeIsClamped() {
        let log = Log()
        let tester = WidgetTester(MaterialSlider(value: 0.5, width: 200, onChanged: { log.value = $0 }))
        let point = Offset(dx: 199.5, dy: 20)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: point))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: point))
        #expect((log.value ?? 0) <= 1)
        #expect((log.value ?? 0) > 0.99)
    }

    // MARK: Roles (Phase 6 roles in Material)

    @Test func controlsReportTheirRolesAndState() {
        let tester = WidgetTester(Column(children: [
            MaterialSwitch(value: true, label: "Wi-Fi", onChanged: { _ in }),
            MaterialCheckbox(checked: false, label: "Agree", onChanged: { _ in }),
            MaterialSlider(value: 0.5, width: 200, label: "Volume", onChanged: { _ in }),
        ]))
        let nodes = tester.runtime.semanticsTree?.children ?? []
        #expect(nodes.count == 3)
        #expect(nodes[0].role == SemanticsRole.toggle)
        #expect(nodes[0].isToggled == true)
        #expect(nodes[0].label == "Wi-Fi")
        #expect(nodes[1].role == SemanticsRole.checkbox)
        #expect(nodes[1].isToggled == false)
        #expect(nodes[2].role == SemanticsRole.slider)
        #expect(nodes[2].value == "50 percent")
    }

    // MARK: Tooltip delay and overlay (P8-3, P8-2)

    @Test func theTooltipWaitsBeforeItShows() {
        let tester = WidgetTester(MaterialTooltip(message: "Save the file", child: Text("Save")))
        hover(tester, at: Offset(dx: 2, dy: 2), frames: 10)
        #expect(tester.find(text: "Save the file").isEmpty)
        for _ in 0..<40 { tester.pump() }
        #expect(tester.find(text: "Save the file").count == 1)
    }

    @Test func aZeroWaitShowsAtOnceAndLeavingHidesIt() {
        let tester = WidgetTester(MaterialTooltip(message: "Hi", waitDuration: .zero, child: Text("Save")))
        hover(tester, at: Offset(dx: 2, dy: 2), frames: 2)
        #expect(tester.find(text: "Hi").count == 1)
        leave(tester, frames: 2)
        #expect(tester.find(text: "Hi").isEmpty)
    }

    @Test func leavingBeforeTheWaitEndsNeverShowsTheBubble() {
        let tester = WidgetTester(MaterialTooltip(message: "Late", child: Text("Save")))
        hover(tester, at: Offset(dx: 2, dy: 2), frames: 5)
        leave(tester, frames: 60)
        #expect(tester.find(text: "Late").isEmpty)
    }

    @Test func aFloatingTooltipDoesNotMoveItsChild() throws {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Column(children: [
            MaterialTooltip(message: "Floats", waitDuration: .zero, overlay: controller, child: Text("Anchor")),
            Text("Below"),
        ])))
        let before = try #require(tester.find(text: "Below").first?.globalFrame)
        hover(tester, at: Offset(dx: 2, dy: 2), frames: 2)
        #expect(controller.entries.count == 1)
        #expect(tester.find(text: "Floats").count == 1)
        let after = try #require(tester.find(text: "Below").first?.globalFrame)
        #expect(before == after)
        leave(tester, frames: 2)
        #expect(controller.entries.isEmpty)
    }

    // MARK: Floating dropdown (P8-2)

    @Test func aFloatingDropdownOpensInTheOverlayAndClosesOnPick() throws {
        let log = Log()
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Column(children: [
            MaterialDropdown(
                options: ["Red", "Blue"], selected: nil, placeholder: "Colour", overlay: controller,
                onChanged: { log.index = $0 }),
            Text("Below"),
        ])))
        let before = try #require(tester.find(text: "Below").first?.globalFrame)
        let header = try #require(tester.find(text: "Colour").first)
        #expect(tester.tap(header))
        #expect(controller.entries.count == 1)
        let after = try #require(tester.find(text: "Below").first?.globalFrame)
        #expect(before == after)

        let blue = try #require(tester.find(text: "Blue").first)
        #expect(tester.tap(blue))
        #expect(log.index == 1)
        #expect(controller.entries.isEmpty)
    }

    @Test func tappingOutsideAFloatingDropdownClosesIt() throws {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Column(children: [
            MaterialDropdown(options: ["Red"], selected: nil, placeholder: "Colour", overlay: controller),
        ])))
        let header = try #require(tester.find(text: "Colour").first)
        #expect(tester.tap(header))
        #expect(controller.entries.count == 1)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 300, dy: 450)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 300, dy: 450)))
        tester.pump()
        #expect(controller.entries.isEmpty)
    }

    // MARK: Block syntax (P8-1)

    @Test func aCardTakesItsContentFromABlock() {
        let tester = WidgetTester(MaterialCard {
            Text("One")
            Text("Two")
        })
        #expect(tester.find(text: "One").count == 1)
        #expect(tester.find(text: "Two").count == 1)
    }

    @Test func aScaffoldTakesItsBodyFromABlock() {
        let tester = WidgetTester(MaterialScaffold(appBar: MaterialAppBar("Title")) {
            Text("Body one")
            Text("Body two")
        })
        #expect(tester.find(text: "Title").count == 1)
        #expect(tester.find(text: "Body one").count == 1)
        #expect(tester.find(text: "Body two").count == 1)
    }

    @Test func aDialogTakesItsBodyFromABlock() {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: Text("Screen")))
        controller.showMaterialDialog(title: "Confirm", actions: [MaterialDialogAction("OK")]) {
            Text("Custom line")
            Text("Another line")
        }
        tester.pump()
        #expect(tester.find(text: "Confirm").count == 1)
        #expect(tester.find(text: "Custom line").count == 1)
        #expect(tester.find(text: "Another line").count == 1)
    }
}
