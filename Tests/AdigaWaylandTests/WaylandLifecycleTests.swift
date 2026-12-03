#if os(Linux)
import AdigaPlatform
import AdigaWayland
import CWayland
import Testing

@Suite("Wayland window lifecycle rules")
struct WaylandLifecycleRuleTests {
    @Test func parsesEachToplevelStateValue() {
        // xdg_toplevel.state values: maximized 1, fullscreen 2, activated 4, suspended 9.
        let states = WaylandLifecycleRules.states(from: [4, 9])
        #expect(states.isActivated)
        #expect(states.isSuspended)
        #expect(!states.isMaximized)
        #expect(!states.isFullscreen)

        let maximised = WaylandLifecycleRules.states(from: [1, 2])
        #expect(maximised.isMaximized)
        #expect(maximised.isFullscreen)
        #expect(!maximised.isActivated)
    }

    @Test func ignoresUnknownStateValues() {
        // Tiled and constrained states (5 to 13) are not used by the framework yet; they must not set anything.
        let states = WaylandLifecycleRules.states(from: [5, 6, 13, 99])
        #expect(states == WaylandWindowStates())
    }

    @Test func readsTheStateArrayOfAConfigure() {
        var values: [UInt32] = [4, 9]
        values.withUnsafeMutableBytes { raw in
            var array = wl_array(size: raw.count, alloc: raw.count, data: raw.baseAddress)
            withUnsafeMutablePointer(to: &array) { pointer in
                #expect(WaylandLifecycleRules.values(from: pointer) == [4, 9])
            }
        }
    }

    @Test func nilArrayGivesNoValues() {
        #expect(WaylandLifecycleRules.values(from: nil).isEmpty)
    }

    @Test func activationMapsToTheAppLifecycle() {
        #expect(WaylandLifecycleRules.lifecycle(for: WaylandWindowStates(isActivated: true)) == .active)
        #expect(WaylandLifecycleRules.lifecycle(for: WaylandWindowStates(isSuspended: true)) == .inactive)
        #expect(WaylandLifecycleRules.lifecycle(for: WaylandWindowStates()) == .inactive)
    }
}
#endif
