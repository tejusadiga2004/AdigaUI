import Testing
import Synchronization
@testable import AdigaFoundation

@Suite struct SchedulingTests {
    @Test func delayedWorkRunsWhenTimeReachesDueTime() {
        let loop = ManualRunLoop()
        let order = Mutex<[String]>([])
        loop.postAfter(.milliseconds(20)) { order.withLock { $0.append("late") } }
        loop.postAfter(.milliseconds(10)) { order.withLock { $0.append("early") } }
        loop.post { order.withLock { $0.append("now") } }

        #expect(loop.advance(by: .milliseconds(5)) == 1)
        #expect(order.withLock { $0 } == ["now"])

        loop.advance(by: .milliseconds(15))
        #expect(order.withLock { $0 } == ["now", "early", "late"])
        #expect(loop.pendingCount == 0)
    }

    @Test func sameDueTimeKeepsSubmissionOrder() {
        let loop = ManualRunLoop()
        let order = Mutex<[Int]>([])
        for i in 0..<3 {
            loop.postAfter(.milliseconds(10)) { order.withLock { $0.append(i) } }
        }
        loop.advance(by: .milliseconds(10))
        #expect(order.withLock { $0 } == [0, 1, 2])
    }

    @Test func taskSchedulerForwardsToRunLoop() {
        let loop = ManualRunLoop()
        let scheduler = TaskScheduler(runLoop: loop, clock: FakeClock())
        let ran = Mutex(false)
        scheduler.schedule(after: .seconds(1)) { ran.withLock { $0 = true } }
        loop.advance(by: .seconds(1))
        #expect(ran.withLock { $0 })
    }
}

@Suite struct PremultipliedColorTests {
    @Test func premultiplyRoundTrip() {
        let c = Color(alpha: 128, red: 200, green: 100, blue: 50)
        let back = Color(premultiplied: c.premultiplied)
        #expect(back.alpha == 128)
        #expect(abs(Int(back.red) - 200) <= 1)
    }

    @Test func overOpaqueSourceHidesDestination() {
        #expect(Color.over(.white, .black) == .white)
    }

    @Test func overHalfTransparentWhiteOnBlack() {
        let out = Color.over(Color(value: 0x80FF_FFFF), .black)
        #expect(abs(Int(out.red) - 128) <= 1)
        #expect(out.alpha == 255)
    }
}
