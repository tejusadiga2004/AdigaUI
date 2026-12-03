#if os(Linux)
import AdigaFoundation
import AdigaPlatform
import CWayland

/// Frame pacing for a Wayland window (E17-S1-T4). `requestCallback` asks the compositor for a `wl_surface.frame`
/// callback, which it sends when it is ready for the next frame. The callback time is the compositor's frame time in
/// milliseconds.
///
/// Rules:
/// - Requests made before one frame callback arrives share it. Each request is called once.
/// - A `wl_surface.frame` request takes effect on the next `wl_surface.commit`. Call `requestCallback`, then present
///   the frame (which commits). Without a commit the callback does not arrive.
/// - Thread-confined: call it, and let the callbacks run, on the thread that owns the `WaylandConnection`.
/// - The clock keeps the window alive, so the surface it paces stays valid.
public final class WaylandFrameClock: VsyncSource, @unchecked Sendable {
    private let connection: WaylandConnection
    /// Keeps the window, and so its `wl_surface`, alive while callbacks are requested.
    private let window: WaylandWindow
    private var waiting: [@Sendable (Duration) -> Void] = []
    /// The `wl_callback` of the frame in flight, if any.
    private var outstanding: OpaquePointer?
    /// libwayland keeps the listener pointer until the callback fires, so the storage lives here (see `ListenerStorage`).
    private var listener: ListenerStorage<wl_callback_listener>?
    /// Drives the fallback while the window is suspended (E17-S1-T14). Nil disables the fallback.
    private let runLoop: AdigaFoundation.RunLoop?
    private var fallbackScheduled = false
    /// True once the compositor has answered a frame request. A surface with no buffer is not mapped, and the compositor
    /// sends no frame callbacks for it, so the first frames come from the timer (E17-S1-T16).
    private var compositorHasSentFrame = false

    /// The fallback interval while the window is suspended: one display frame at 60 Hz.
    public static let fallbackInterval = Duration.milliseconds(16)

    /// `runLoop` is the loop that runs on the window's thread. With it, a suspended window (hidden or occluded, which
    /// gets no frame callbacks) still gets its frames from a timer (E17-S1-T14).
    public init(connection: WaylandConnection, window: WaylandWindow, runLoop: AdigaFoundation.RunLoop? = nil) {
        self.connection = connection
        self.window = window
        self.runLoop = runLoop
    }

    deinit {
        // A callback still in flight would call back into this object after it is freed. Destroy it first.
        if let outstanding { wl_callback_destroy(outstanding) }
    }

    public func requestCallback(_ callback: @escaping @Sendable (Duration) -> Void) {
        waiting.append(callback)
        if outstanding == nil {
            requestFrameFromCompositor()
        }
        // Armed on every request: the window may become suspended after the request, and a suspended window gets no
        // callback. The timer does nothing unless the window is suspended when it fires.
        scheduleFallback()
    }

    private func requestFrameFromCompositor() {
        guard let frame = wl_surface_frame(window.surface) else { return }
        let storage = ListenerStorage(wl_callback_listener(done: { data, callback, time in
            guard let data else { return }
            let clock = Unmanaged<WaylandFrameClock>.fromOpaque(data).takeUnretainedValue()
            clock.handleDone(callback: callback, time: time)
        }))
        outstanding = frame
        listener = storage
        wl_callback_add_listener(frame, storage.pointer, Unmanaged.passUnretained(self).toOpaque())
        // The request takes effect on a commit, and the compositor sends no callback until one. Commit now, without a
        // new buffer, so the request is not stranded when no frame is presented next (E17-S1-T16). The buffer attached
        // by the last present stays in place.
        wl_surface_commit(window.surface)
        _ = wl_display_flush(connection.display)
    }

    /// While the window is suspended the compositor sends no frame callbacks, so run the waiting callbacks from a timer.
    private func scheduleFallback() {
        guard let runLoop, !fallbackScheduled else { return }
        fallbackScheduled = true
        runLoop.postAfter(Self.fallbackInterval) { [self] in
            fireFallback()
        }
    }

    private func fireFallback() {
        fallbackScheduled = false
        guard !waiting.isEmpty, window.states.isSuspended || !compositorHasSentFrame else { return }
        let ready = waiting
        waiting = []
        let stamp = Duration.milliseconds(Int(WaylandRunLoop.monotonicNanoseconds() / 1_000_000))
        for callback in ready {
            callback(stamp)
        }
    }

    private func handleDone(callback: OpaquePointer?, time: UInt32) {
        // The client destroys the callback object here; the compositor has already finished with it.
        compositorHasSentFrame = true
        let ready = waiting
        waiting = []
        outstanding = nil
        listener = nil
        if let callback { wl_callback_destroy(callback) }
        let stamp = Duration.milliseconds(Int(time))
        for callback in ready {
            callback(stamp)
        }
    }
}
#endif
