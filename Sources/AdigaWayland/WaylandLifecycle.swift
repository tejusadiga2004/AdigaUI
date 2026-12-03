#if os(Linux)
import AdigaPlatform
import CWayland

/// The `xdg_toplevel` states a window reports (E17-S1-T14).
public struct WaylandWindowStates: Equatable, Sendable {
    /// The window has keyboard focus (`XDG_TOPLEVEL_STATE_ACTIVATED`).
    public var isActivated = false
    public var isMaximized = false
    public var isFullscreen = false
    /// The compositor hides or occludes the window. It sends no frame callbacks while this is set, so the frame clock
    /// falls back to a timer (`WaylandFrameClock`).
    public var isSuspended = false

    public init(
        isActivated: Bool = false, isMaximized: Bool = false, isFullscreen: Bool = false, isSuspended: Bool = false
    ) {
        self.isActivated = isActivated
        self.isMaximized = isMaximized
        self.isFullscreen = isFullscreen
        self.isSuspended = isSuspended
    }
}

/// Window lifecycle rules for Wayland, kept apart so they can be tested without a compositor (E17-S1-T14).
public enum WaylandLifecycleRules {
    /// The states from the raw `xdg_toplevel` state values. Unknown values are ignored, as the protocol allows.
    public static func states(from values: [UInt32]) -> WaylandWindowStates {
        WaylandWindowStates(
            isActivated: values.contains(XDG_TOPLEVEL_STATE_ACTIVATED.rawValue),
            isMaximized: values.contains(XDG_TOPLEVEL_STATE_MAXIMIZED.rawValue),
            isFullscreen: values.contains(XDG_TOPLEVEL_STATE_FULLSCREEN.rawValue),
            isSuspended: values.contains(XDG_TOPLEVEL_STATE_SUSPENDED.rawValue))
    }

    /// The raw state values in a configure's `wl_array` (an array of `uint32`).
    public static func values(from array: UnsafeMutablePointer<wl_array>?) -> [UInt32] {
        guard let array, let data = array.pointee.data else { return [] }
        let count = array.pointee.size / MemoryLayout<UInt32>.size
        return (0..<count).map { data.loadUnaligned(fromByteOffset: $0 * MemoryLayout<UInt32>.size, as: UInt32.self) }
    }

    /// The app lifecycle for a window: active when it has focus, inactive otherwise.
    public static func lifecycle(for states: WaylandWindowStates) -> AppLifecycleState {
        states.isActivated ? .active : .inactive
    }
}
#endif
