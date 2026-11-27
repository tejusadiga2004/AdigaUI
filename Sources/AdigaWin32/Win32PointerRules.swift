// Pointer rules for the Win32 embedder that do not need a window: when to ask Windows for a leave message, and how
// wheel deltas become logical points. Kept apart from the window code so they can be tested. Windows only.

#if os(Windows)

/// Tracks whether the pointer is inside the window. Windows reports leaving only after the app asks for it with
/// `TrackMouseEvent`, so the first move of each stay in the window asks once, and `WM_MOUSELEAVE` re-arms it.
struct MouseLeaveTracker: Equatable, Sendable {
    /// True from the first move of a stay in the window until the pointer leaves.
    private(set) var isTracking = false

    /// Call on each `WM_MOUSEMOVE`. Returns true when the caller must ask Windows for a leave message.
    mutating func noteMove() -> Bool {
        guard !isTracking else { return false }
        isTracking = true
        return true
    }

    /// Call on `WM_MOUSELEAVE`.
    mutating func noteLeave() {
        isTracking = false
    }
}

/// Converts wheel deltas (`WHEEL_DELTA` units, 120 per notch) into logical points. One notch is 40 points, as the
/// vertical wheel has always used.
enum Win32WheelRules {
    static let pointsPerNotch = 40.0
    static let wheelDeltaPerNotch = 120.0

    /// Points for a wheel delta. Positive is forward for the vertical wheel and rightward for the horizontal wheel.
    static func points(forWheelDelta delta: Int16) -> Double {
        Double(delta) / wheelDeltaPerNotch * pointsPerNotch
    }
}

#endif
