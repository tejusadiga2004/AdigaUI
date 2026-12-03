#if os(Linux)
import Foundation
import Synchronization
import Testing
import AdigaWayland

/// Tests for `WaylandRunLoop` (E17-S1-T12). They need a live Wayland compositor, like the other Wayland tests.
@Suite("WaylandRunLoop", .enabled(if: waylandCompositorAvailable()))
@MainActor
struct WaylandRunLoopTests {
    @Test func postedWorkFromAnotherThreadRunsOnTheOwnerThread() throws {
        let connection = try WaylandConnection()
        let loop = try WaylandRunLoop(connection: connection)
        let ranOnOwner = Mutex(false)
        let ownerThread = pthread_self()
        let done = Mutex(false)

        let worker = Thread {
            loop.post {
                ranOnOwner.withLock { $0 = pthread_equal(pthread_self(), ownerThread) != 0 }
                done.withLock { $0 = true }
            }
        }
        worker.start()

        let deadline = Date().addingTimeInterval(5)
        while !done.withLock({ $0 }) && Date() < deadline {
            loop.runOnce(timeout: .milliseconds(50))
        }
        #expect(done.withLock { $0 })
        #expect(ranOnOwner.withLock { $0 })
    }

    @Test func postedWorkRunsInOrder() throws {
        let connection = try WaylandConnection()
        let loop = try WaylandRunLoop(connection: connection)
        let order = Mutex<[Int]>([])

        for index in 0..<5 {
            loop.post { order.withLock { $0.append(index) } }
        }
        loop.runOnce(timeout: .milliseconds(10))
        #expect(order.withLock { $0 } == [0, 1, 2, 3, 4])
    }

    @Test func delayedWorkWaitsForItsDeadline() throws {
        let connection = try WaylandConnection()
        let loop = try WaylandRunLoop(connection: connection)
        let fired = Mutex(false)
        let start = WaylandRunLoop.monotonicNanoseconds()

        loop.postAfter(.milliseconds(100)) { fired.withLock { $0 = true } }

        loop.runOnce(timeout: .milliseconds(10))
        #expect(fired.withLock { $0 } == false)

        let deadline = Date().addingTimeInterval(5)
        while !fired.withLock({ $0 }) && Date() < deadline {
            loop.runOnce(timeout: .milliseconds(200))
        }
        let elapsed = WaylandRunLoop.monotonicNanoseconds() - start
        #expect(fired.withLock { $0 })
        #expect(elapsed >= 100_000_000)
    }

    @Test func timersFireEarliestFirst() throws {
        let connection = try WaylandConnection()
        let loop = try WaylandRunLoop(connection: connection)
        let order = Mutex<[String]>([])

        loop.postAfter(.milliseconds(60)) { order.withLock { $0.append("late") } }
        loop.postAfter(.milliseconds(20)) { order.withLock { $0.append("early") } }

        let deadline = Date().addingTimeInterval(5)
        while order.withLock({ $0.count }) < 2 && Date() < deadline {
            loop.runOnce(timeout: .milliseconds(100))
        }
        #expect(order.withLock { $0 } == ["early", "late"])
    }

    @Test func runOnceReturnsWithinItsTimeoutWhenIdle() throws {
        let connection = try WaylandConnection()
        let loop = try WaylandRunLoop(connection: connection)
        let start = WaylandRunLoop.monotonicNanoseconds()
        loop.runOnce(timeout: .milliseconds(50))
        let elapsed = WaylandRunLoop.monotonicNanoseconds() - start
        #expect(elapsed < 2_000_000_000)
    }
}
#endif
