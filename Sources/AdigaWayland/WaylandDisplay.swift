#if os(Linux)
import CWayland

/// Whether a Wayland compositor is reachable. Opens and closes a connection; it does not keep one.
/// S0 link check for E17. The host (E17-S1-T1) keeps its own connection.
public func waylandCompositorAvailable() -> Bool {
    guard let display = wl_display_connect(nil) else { return false }
    wl_display_disconnect(display)
    return true
}
#endif
