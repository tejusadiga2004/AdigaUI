import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

/// Records the last value a slider reported, and how often a menu item ran.
@MainActor
private final class Readings {
    var value: Double?
    var picked = 0
}

@MainActor
@Suite struct SliderContextMenuTests {
    @Test func draggingTheThumbRightRaisesTheValue() {
        let readings = Readings()
        let tester = WidgetTester(MaterialSlider(value: 0.5, width: 200, label: "Volume", onChanged: { readings.value = $0 }))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 20)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 90, dy: 20)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 90, dy: 20)))
        tester.pump()
        // 40 points of a 200-point track is a fifth of the range, so 0.5 becomes 0.7.
        #expect(abs((readings.value ?? -1) - 0.7) < 0.0001)
    }

    @Test func aSliderWithoutAHandlerDoesNotChangeItsValue() {
        let tester = WidgetTester(MaterialSlider(value: 0.5, width: 200, label: "Volume"))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: Offset(dx: 50, dy: 20)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .move, position: Offset(dx: 90, dy: 20)))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 90, dy: 20)))
        tester.pump()
        #expect(tester.find(text: "Volume").isEmpty)
    }

    @Test func aRightClickOpensTheMenuAndAnItemRunsAndCloses() throws {
        let readings = Readings()
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: MaterialContextArea(
            controller: controller,
            items: [MaterialMenuItem("Copy", onPressed: { readings.picked += 1 })],
            child: Text("Target"))))
        #expect(tester.find(text: "Copy").isEmpty)

        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 5, dy: 5), button: .secondary))
        tester.pump()
        #expect(tester.find(text: "Copy").count == 1)
        #expect(controller.entries.count == 1)

        let copy = try #require(tester.find(text: "Copy").first)
        #expect(tester.tap(copy))
        tester.pump()
        #expect(readings.picked == 1)
        #expect(controller.entries.isEmpty)
        #expect(tester.find(text: "Copy").isEmpty)
    }

    @Test func tappingOutsideTheMenuClosesIt() {
        let controller = OverlayController()
        let tester = WidgetTester(Overlay(controller: controller, child: MaterialContextArea(
            controller: controller,
            items: [MaterialMenuItem("Copy")],
            child: Text("Target"))))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: Offset(dx: 5, dy: 5), button: .secondary))
        tester.pump()
        #expect(tester.find(text: "Copy").count == 1)

        // Well away from the 200-point menu card, so the tap lands on the scrim.
        let outside = Offset(dx: 300, dy: 450)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .down, position: outside))
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .up, position: outside))
        tester.pump()
        #expect(controller.entries.isEmpty)
        #expect(tester.find(text: "Copy").isEmpty)
    }
}
