import AdigaPlatform
import Testing

@Suite("Resize coalescing on Linux (E11-S1-T9, E17-S4-T2)")
struct ResizeCoalescerTests {
    private func size(_ width: Int, _ height: Int) -> SurfaceSize {
        SurfaceSize(width: width, height: height, scale: 2)
    }

    @Test func emptyCoalescerHasNothingToTake() {
        var coalescer = ResizeCoalescer()
        #expect(!coalescer.hasPending)
        #expect(coalescer.take() == nil)
    }

    @Test func aBurstKeepsOnlyTheLatestSize() {
        var coalescer = ResizeCoalescer()
        coalescer.submit(size(100, 100))
        coalescer.submit(size(110, 105))
        coalescer.submit(size(120, 110))
        #expect(coalescer.hasPending)
        #expect(coalescer.take() == size(120, 110))
    }

    @Test func takingClearsThePendingSize() {
        var coalescer = ResizeCoalescer()
        coalescer.submit(size(80, 60))
        #expect(coalescer.take() == size(80, 60))
        #expect(!coalescer.hasPending)
        #expect(coalescer.take() == nil)
    }

    @Test func aNewSizeAfterTakingIsPendingAgain() {
        var coalescer = ResizeCoalescer()
        coalescer.submit(size(80, 60))
        _ = coalescer.take()
        coalescer.submit(size(90, 70))
        #expect(coalescer.take() == size(90, 70))
    }
}
