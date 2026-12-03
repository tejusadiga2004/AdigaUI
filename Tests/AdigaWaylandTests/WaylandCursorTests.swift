#if os(Linux)
import AdigaPlatform
import AdigaWayland
import Testing

@Suite("Wayland cursor rules")
@MainActor
struct WaylandCursorRuleTests {
    @Test func mapsEachFrameworkShapeToACursorShapeProtocolValue() {
        // Values from wp_cursor_shape_device_v1.shape: default 1, pointer 4, text 9, crosshair 8, ew 26, ns 27, not-allowed 15.
        #expect(WaylandCursorRules.shape(for: .arrow) == 1)
        #expect(WaylandCursorRules.shape(for: .pointingHand) == 4)
        #expect(WaylandCursorRules.shape(for: .iBeam) == 9)
        #expect(WaylandCursorRules.shape(for: .crosshair) == 8)
        #expect(WaylandCursorRules.shape(for: .resizeHorizontal) == 26)
        #expect(WaylandCursorRules.shape(for: .resizeVertical) == 27)
        #expect(WaylandCursorRules.shape(for: .notAllowed) == 15)
    }
}

@Suite("Wayland cursor", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandCursorLiveTests {
    @Test func attachesToThePointerWhenTheCompositorHasTheProtocol() throws {
        let connection = try WaylandConnection()
        guard connection.seatCapabilities & WaylandPointer.pointerCapability != 0 else { return }
        let pointer = try WaylandPointer(connection: connection)
        // Setting a shape before any pointer enter has no serial, so it is skipped and must not fail.
        guard let cursor = try? WaylandCursor(connection: connection, pointer: pointer) else { return }
        cursor.setCursor(.pointingHand)
        connection.roundtrip()
    }
}
#endif
