#if os(Linux)
import AdigaRenderer
import AdigaWayland
import Foundation
import Synchronization
import Testing

@Suite("Wayland frame clock", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandFrameClockTests {
    /// Dispatches events until `done` is true or the time runs out.
    private func dispatch(_ connection: WaylandConnection, until done: () -> Bool) {
        let deadline = Date().addingTimeInterval(5)
        while !done() && Date() < deadline {
            connection.roundtrip()
        }
    }

    @Test func frameCallbackArrivesAfterACommit() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "frame test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let clock = WaylandFrameClock(connection: connection, window: window)
        let framebuffer = Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 128, count: 64 * 48 * 4))
        let stamp = Mutex<Duration?>(nil)

        clock.requestCallback { time in stamp.withLock { $0 = time } }
        surface.present(framebuffer)
        dispatch(connection) { stamp.withLock { $0 != nil } }

        #expect(stamp.withLock { $0 } != nil)
    }

    @Test func requestsBeforeOneFrameShareIt() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "frame share test", width: 64, height: 48)
        let surface = WaylandShmSurface(connection: connection, window: window)
        let clock = WaylandFrameClock(connection: connection, window: window)
        let framebuffer = Framebuffer(width: 64, height: 48, pixels: [UInt8](repeating: 128, count: 64 * 48 * 4))
        let count = Mutex(0)

        clock.requestCallback { _ in count.withLock { $0 += 1 } }
        clock.requestCallback { _ in count.withLock { $0 += 1 } }
        surface.present(framebuffer)
        dispatch(connection) { count.withLock { $0 } >= 2 }
        // Let any extra frame callback arrive before the count is checked.
        for _ in 0..<3 { connection.roundtrip() }

        #expect(count.withLock { $0 } == 2)
    }

    @Test func noCommitMeansNoFrameCallback() throws {
        let connection = try WaylandConnection()
        let window = try WaylandWindow(connection: connection, title: "frame no commit test", width: 64, height: 48)
        let clock = WaylandFrameClock(connection: connection, window: window)
        let fired = Mutex(false)

        clock.requestCallback { _ in fired.withLock { $0 = true } }
        for _ in 0..<5 { connection.roundtrip() }

        #expect(fired.withLock { $0 } == false)
    }
}
#endif
