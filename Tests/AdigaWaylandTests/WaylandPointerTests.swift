#if os(Linux)
import AdigaPlatform
import AdigaWayland
import Foundation
import Testing

@Suite("Wayland pointer rules")
@MainActor
struct WaylandPointerRuleTests {
    @Test func mapsTheThreeMouseButtonsAndIgnoresTheRest() {
        #expect(WaylandPointerRules.button(forLinuxCode: 0x110) == .primary)
        #expect(WaylandPointerRules.button(forLinuxCode: 0x111) == .secondary)
        #expect(WaylandPointerRules.button(forLinuxCode: 0x112) == .middle)
        #expect(WaylandPointerRules.button(forLinuxCode: 0x113) == nil)
        #expect(WaylandPointerRules.button(forLinuxCode: 0) == nil)
    }

    @Test func convertsFixedPointCoordinates() {
        #expect(WaylandPointerRules.logical(fromFixed: 256) == 1)
        #expect(WaylandPointerRules.logical(fromFixed: 128) == 0.5)
        #expect(WaylandPointerRules.logical(fromFixed: -512) == -2)
    }

    @Test func flipsVerticalScrollToTheFrameworkConvention() {
        // Wayland: positive vertical means scrolling down. The framework: positive dy means the wheel turned forward.
        let down = WaylandPointerRules.scrollDelta(vertical: 15, horizontal: 0)
        #expect(down.dy == -15)
        #expect(down.dx == 0)

        let right = WaylandPointerRules.scrollDelta(vertical: 0, horizontal: 10)
        #expect(right.dx == 10)
        #expect(right.dy == 0)
    }
}

@Suite("Wayland pointer", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandPointerLiveTests {
    @Test func attachesToTheSeatWhenItHasAPointer() throws {
        let connection = try WaylandConnection()
        // The seat's capabilities arrive during the roundtrips in `init`. Without a pointer the test has nothing to check.
        guard connection.seatCapabilities & WaylandPointer.pointerCapability != 0 else { return }
        let pointer = try WaylandPointer(connection: connection)
        #expect(pointer.enterSerial == 0)
    }
}
#endif
