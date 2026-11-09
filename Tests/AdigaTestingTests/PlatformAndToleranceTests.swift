import Testing
import Synchronization
import AdigaFoundation
import AdigaPlatform
import AdigaRenderer
import AdigaTesting

@MainActor
@Suite struct HeadlessPlatformTests {
    @Test func vsyncDeliversFakeClockTime() {
        let platform = HeadlessPlatform()
        let received = Mutex<[Duration]>([])
        platform.vsync.requestCallback { time in received.withLock { $0.append(time) } }
        platform.clock.advance(by: .milliseconds(16))
        platform.fakeVsync.tick()
        #expect(received.withLock { $0 } == [.milliseconds(16)])
        #expect(platform.fakeVsync.tick() == 0, "callbacks are one-shot")
    }

    @Test func injectedEventsArriveInOrder() async {
        let platform = HeadlessPlatform()
        platform.inject(.key(KeyEvent(key: "a", isDown: true)))
        platform.inject(.resized(width: 10, height: 10, scale: 2))
        platform.finishInput()
        var events: [PlatformEvent] = []
        for await event in platform.inputEvents { events.append(event) }
        #expect(events == [.key(KeyEvent(key: "a", isDown: true)), .resized(width: 10, height: 10, scale: 2)])
    }

    @Test func headlessSurfaceKeepsLastFrame() {
        let surface = HeadlessSurface(width: 2, height: 2)
        #expect(surface.presentedFrame == nil)
        surface.present(Framebuffer(width: 2, height: 2, fill: .black))
        #expect(surface.presentedFrame?.color(x: 0, y: 0) == .black)
    }
}

@Suite struct GoldenToleranceTests {
    @Test func rawEncodingRoundTrip() throws {
        let fb = Framebuffer(width: 3, height: 2, fill: Color(value: 0xFF10_2030))
        let decoded = try Golden.decodeRaw(Golden.encodeRaw(fb))
        #expect(decoded == fb)
    }

    @Test func malformedRawIsRejected() {
        #expect(throws: Golden.GoldenError.self) {
            try Golden.decodeRaw([0, 0, 0, 1, 0, 0, 0, 1, 1])
        }
    }
}
