#if os(Linux)
import AdigaFoundation
import CWayland
import Synchronization
#if canImport(Glibc)
import Glibc
#endif

/// The Wayland host's run loop (E17-S1-T12): one thread waits in `poll` on the Wayland display, on a wake-up `eventfd`
/// and on the next timer deadline.
///
/// - `post` may be called from any thread. The work runs on the loop's thread, after the eventfd wakes the loop.
/// - `postAfter` keeps deadlines in a list and sets the poll timeout to the nearest one. This is the same behaviour as a
///   `timerfd` per timer, with one descriptor fewer per timer.
/// - Wayland events are read and dispatched on the loop's thread, using libwayland's prepare-read protocol.
///
/// The loop must be run on the thread that created it (the host's main thread). `runOnce` checks this.
public final class WaylandRunLoop: AdigaFoundation.RunLoop, @unchecked Sendable {
    private struct Timer {
        let deadline: UInt64
        let sequence: UInt64
        let work: @Sendable () -> Void
    }

    private struct State {
        var posted: [@Sendable () -> Void] = []
        var timers: [Timer] = []
        var nextSequence: UInt64 = 0
    }

    private let connection: WaylandConnection
    private let owner: pthread_t
    private let wakeFD: Int32
    private let state = Mutex(State())

    /// Creates the loop for `connection`. Call this on the thread that will run the loop.
    public init(connection: WaylandConnection) throws {
        self.connection = connection
        owner = pthread_self()
        let fd = eventfd(0, Int32(EFD_NONBLOCK) | Int32(EFD_CLOEXEC))
        guard fd >= 0 else { throw WaylandError.missingGlobal("eventfd") }
        wakeFD = fd
    }

    deinit {
        close(wakeFD)
    }

    public func post(_ work: @escaping @Sendable () -> Void) {
        state.withLock { $0.posted.append(work) }
        wake()
    }

    public func postAfter(_ delay: Duration, _ work: @escaping @Sendable () -> Void) {
        let deadline = Self.monotonicNanoseconds() + Self.nanoseconds(delay)
        state.withLock { state in
            state.timers.append(Timer(deadline: deadline, sequence: state.nextSequence, work: work))
            state.nextSequence += 1
        }
        wake()
    }

    /// Runs one iteration: sends requests, waits for Wayland events, posted work or a timer, then runs what is due.
    /// `timeout` caps the wait; nil waits until something happens.
    public func runOnce(timeout: Duration? = nil) {
        precondition(pthread_equal(pthread_self(), owner) != 0, "WaylandRunLoop must run on the thread that created it")
        let display = connection.display

        // Dispatch events that are already queued, then take the read lock libwayland needs before polling.
        while wl_display_prepare_read(display) != 0 {
            _ = wl_display_dispatch_pending(display)
        }
        _ = wl_display_flush(display)

        var pollTimeout = timeoutMilliseconds(cap: timeout)
        if hasPostedWork() { pollTimeout = 0 }

        var fds = [
            pollfd(fd: wl_display_get_fd(display), events: Int16(POLLIN), revents: 0),
            pollfd(fd: wakeFD, events: Int16(POLLIN), revents: 0),
        ]
        let ready = poll(&fds, 2, pollTimeout)
        if ready > 0 && fds[0].revents & Int16(POLLIN) != 0 {
            _ = wl_display_read_events(display)
        } else {
            wl_display_cancel_read(display)
        }
        _ = wl_display_dispatch_pending(display)
        connection.dispatchDecorations()

        if fds[1].revents & Int16(POLLIN) != 0 {
            drainWakeFD()
        }
        runPosted()
        runDueTimers()
    }

    /// Runs iterations until `condition` returns false. Used by the host's main loop.
    public func run(while condition: () -> Bool) {
        while condition() {
            runOnce(timeout: nil)
        }
    }

    private func wake() {
        var one: UInt64 = 1
        _ = withUnsafeBytes(of: &one) { write(wakeFD, $0.baseAddress, 8) }
    }

    private func drainWakeFD() {
        var value: UInt64 = 0
        _ = withUnsafeMutableBytes(of: &value) { read(wakeFD, $0.baseAddress, 8) }
    }

    private func hasPostedWork() -> Bool {
        state.withLock { !$0.posted.isEmpty }
    }

    /// Runs the work posted so far, in order. Work posted while running waits for the next iteration.
    private func runPosted() {
        let work = state.withLock { state -> [@Sendable () -> Void] in
            let taken = state.posted
            state.posted = []
            return taken
        }
        for item in work {
            item()
        }
    }

    /// Runs the timers whose deadline has passed, earliest first.
    private func runDueTimers() {
        let now = Self.monotonicNanoseconds()
        let due = state.withLock { state -> [Timer] in
            let ready = state.timers.filter { $0.deadline <= now }
            state.timers.removeAll { $0.deadline <= now }
            return ready.sorted { ($0.deadline, $0.sequence) < ($1.deadline, $1.sequence) }
        }
        for timer in due {
            timer.work()
        }
    }

    /// The poll timeout in milliseconds: until the nearest timer, capped by `cap`. -1 waits without a limit.
    private func timeoutMilliseconds(cap: Duration?) -> Int32 {
        let now = Self.monotonicNanoseconds()
        let nearest = state.withLock { state in state.timers.map(\.deadline).min() }
        var nanos: UInt64? = nil
        if let nearest {
            nanos = nearest > now ? nearest - now : 0
        }
        if let cap {
            let capNanos = Self.nanoseconds(cap)
            nanos = min(nanos ?? capNanos, capNanos)
        }
        guard let nanos else { return -1 }
        // Round up so a 0.5 ms timer does not spin.
        return Int32(min((nanos + 999_999) / 1_000_000, UInt64(Int32.max)))
    }

    static func nanoseconds(_ duration: Duration) -> UInt64 {
        let parts = duration.components
        let seconds = max(parts.seconds, 0)
        let attos = max(parts.attoseconds, 0)
        return UInt64(seconds) * 1_000_000_000 + UInt64(attos / 1_000_000_000)
    }

    /// The clock the loop uses for deadlines (CLOCK_MONOTONIC), in nanoseconds.
    public static func monotonicNanoseconds() -> UInt64 {
        var now = timespec()
        clock_gettime(CLOCK_MONOTONIC, &now)
        return UInt64(now.tv_sec) * 1_000_000_000 + UInt64(now.tv_nsec)
    }
}
#endif
