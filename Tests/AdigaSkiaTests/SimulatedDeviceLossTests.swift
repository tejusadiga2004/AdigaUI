#if os(Windows)
import Testing

@testable import AdigaSkia

@Suite("Simulated device loss (E16 device-loss path)")
struct SimulatedDeviceLossTests {
    @Test func zeroIntervalNeverSimulatesALoss() {
        for frame in 1...100 {
            #expect(!SkiaD3DRenderer.simulatesLoss(frame: frame, interval: 0))
        }
    }

    @Test func everyNthFrameSimulatesALoss() {
        let losses = (1...20).filter { SkiaD3DRenderer.simulatesLoss(frame: $0, interval: 5) }
        #expect(losses == [5, 10, 15, 20])
    }

    @Test func intervalOneSimulatesEveryFrame() {
        #expect((1...10).allSatisfy { SkiaD3DRenderer.simulatesLoss(frame: $0, interval: 1) })
    }

    @Test func frameZeroIsNotALoss() {
        #expect(!SkiaD3DRenderer.simulatesLoss(frame: 0, interval: 3))
    }
}
#endif
