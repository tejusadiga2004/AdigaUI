#if os(Linux)
import AdigaPlatform
import AdigaRenderer
import AdigaWayland
import Testing

// Needs a running Wayland compositor (WAYLAND_DISPLAY). Skipped when none is reachable.
@Suite("Wayland multi-window", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandMultiWindowTests {
    @Test func openedWindowHasItsOwnSurfaceAndConfiguredSize() throws {
        let first = try WaylandHost(config: WindowConfig(title: "first", width: 320, height: 200))
        let second = try first.openWindow(config: WindowConfig(title: "second", width: 240, height: 160))
        // Each window has its own wl_surface, and the compositor configures both.
        #expect(first.window.surface != second.window.surface)
        #expect(first.window.configuredSize != nil)
        #expect(second.window.configuredSize != nil)
        #expect(second.window.isCloseRequested == false)
    }

    /// Closing a secondary window unmaps it and leaves the first one open.
    @Test func closingASecondWindowLeavesTheFirstOpen() throws {
        let first = try WaylandHost(config: WindowConfig(title: "first", width: 320, height: 200))
        let second = try first.openWindow(config: WindowConfig(title: "second", width: 240, height: 160))
        second.window.close()
        #expect(second.window.isClosed)
        #expect(first.window.isClosed == false)
        #expect(first.window.configuredSize != nil)
        // A closed window presents nothing, so a frame does not reattach its buffer.
        second.surface.present(Framebuffer(width: 4, height: 4, pixels: [UInt8](repeating: 255, count: 64)))
        #expect(second.surface.committedFrames == 0)
    }

    @Test func aSecondWindowOnTheSameConnection() throws {
        let first = try WaylandHost(config: WindowConfig(title: "first", width: 320, height: 200))
        let second = try first.openWindow(config: WindowConfig(title: "second", width: 240, height: 160))
        #expect(first.connection === second.connection)
    }
}
#endif
