#if os(Linux)
import Testing

import AdigaWayland

// These tests need a running Wayland compositor (WAYLAND_DISPLAY). They are skipped when none is reachable.
@Suite("Wayland connection")
struct WaylandConnectionTests {
    @Test(.enabled(if: waylandCompositorAvailable()))
    func bindsRequiredGlobals() throws {
        let connection = try WaylandConnection()
        #expect(connection.compositor != nil)
        #expect(connection.shm != nil)
        #expect(connection.xdgWmBase != nil)
    }

    @Test(.enabled(if: waylandCompositorAvailable()))
    func boundVersionsDoNotExceedSupported() throws {
        let connection = try WaylandConnection()
        for (name, version) in connection.boundVersions {
            #expect(version >= 1, "\(name) bound at version 0")
        }
        #expect(connection.boundVersions["wl_compositor"] != nil)
        #expect(connection.boundVersions["xdg_wm_base"] != nil)
    }
}
#endif

#if os(Linux)
@Suite("Wayland window")
struct WaylandWindowTests {
    @Test(.enabled(if: waylandCompositorAvailable()))
    func createsWindowAndReceivesConfigure() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "Adiga test", width: 480, height: 320)
        #expect(window.configuredSize != nil)
        #expect((window.configuredSize?.width ?? 0) > 0)
        #expect((window.configuredSize?.height ?? 0) > 0)
        #expect(window.lastAckedSerial != nil)
        #expect(window.isCloseRequested == false)
        window.setTitle("Adiga test renamed")
    }
}
#endif
