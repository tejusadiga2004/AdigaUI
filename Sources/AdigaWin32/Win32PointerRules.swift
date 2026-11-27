// Window and pointer rules for the Win32 embedder that do not need a window: when to ask Windows for a leave message,
// how wheel deltas become logical points, and how activation messages become app lifecycle states. Kept apart from the
// window code so they can be tested. Windows only.

#if os(Windows)
import AdigaPlatform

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

/// What `LiveResizeState` asks the window to do with a size change.
enum LiveResizeAction: Equatable, Sendable {
    /// Not in a live resize: deliver the size now.
    case deliverNow
    /// In a live resize, and no flush is scheduled: ask for one at the next composition.
    case scheduleFlush
    /// In a live resize, and a flush is already scheduled: the size is held for it.
    case wait
}

/// Holds the sizes of a live resize (the drag of a window edge). Windows runs the drag in a modal loop, so `WM_SIZE`
/// arrives many times per second. The latest size is kept and delivered once per composition, and at the end of the
/// drag. Outside a drag every size is delivered at once.
struct LiveResizeState: Sendable {
    private(set) var isLive = false
    private var coalescer = ResizeCoalescer()
    private var flushScheduled = false

    /// `WM_ENTERSIZEMOVE`: a drag has started.
    mutating func beginLive() {
        isLive = true
    }

    /// Records a size from `WM_SIZE` and says what to do with it.
    mutating func submit(_ size: SurfaceSize) -> LiveResizeAction {
        guard isLive else { return .deliverNow }
        coalescer.submit(size)
        if flushScheduled { return .wait }
        flushScheduled = true
        return .scheduleFlush
    }

    /// Takes the held size and clears the scheduled flush. Call at each composition that was asked for, and at the end
    /// of the drag. Nil when no size is held.
    mutating func takeFlush() -> SurfaceSize? {
        flushScheduled = false
        return coalescer.take()
    }

    /// `WM_EXITSIZEMOVE`: the drag has ended. Returns the last held size so the end state is delivered.
    mutating func endLive() -> SurfaceSize? {
        isLive = false
        return takeFlush()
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

/// Turns the DPI in `WM_DPICHANGED` into the device-pixel scale (the 100 percent DPI is 96).
enum Win32DPIRules {
    static let defaultDPI = 96.0

    /// The scale for a `WM_DPICHANGED` `wParam`, from its low word (the X DPI). Nil for a zero DPI.
    static func scale(forDPIChangedWParam wParam: UInt) -> Double? {
        let dpi = wParam & 0xFFFF
        guard dpi > 0 else { return nil }
        return Double(dpi) / defaultDPI
    }
}

/// Maps `WM_ACTIVATE` to the app lifecycle, as `AppRuntime` expects from every embedder.
enum Win32ActivationRules {
    /// `WA_INACTIVE`: the window is being deactivated.
    static let inactive: UInt16 = 0
    /// `WA_ACTIVE` and `WA_CLICKACTIVE` (activated by a mouse click): the window is now active.
    static let activeByKeyboardOrCode: UInt16 = 1
    static let activeByClick: UInt16 = 2

    /// The state for a `WM_ACTIVATE` `wParam`, from its low word. Nil for values this rule does not know.
    static func lifecycleState(forActivateWParam wParam: UInt) -> AppLifecycleState? {
        switch UInt16(truncatingIfNeeded: wParam & 0xFFFF) {
        case inactive: return .inactive
        case activeByKeyboardOrCode, activeByClick: return .active
        default: return nil
        }
    }
}

#endif
