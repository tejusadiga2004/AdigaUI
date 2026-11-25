import AdigaFoundation
import Testing
@testable import AdigaFramework

@Suite("Scrollbar thumb geometry (E14-S2-T5)")
struct ScrollbarGeometryTests {
    private func thumb(
        content: Double = 200, viewport: Double = 100, offset: Double = 0, track: Double = 100, minLength: Double = 24
    ) -> ScrollbarThumb? {
        ScrollbarGeometry.thumb(
            trackLength: track,
            viewportExtent: viewport,
            contentExtent: content,
            offset: offset,
            maxScrollExtent: Swift.max(content - viewport, 0),
            minThumbLength: minLength)
    }

    @Test func noThumbWhenTheContentFits() {
        #expect(thumb(content: 80, viewport: 100) == nil)
        #expect(thumb(content: 100, viewport: 100) == nil)
    }

    @Test func thumbLengthIsTheVisibleShareOfTheTrack() {
        // Half the content is visible, so the thumb is half the track.
        #expect(thumb()?.length == 50)
    }

    @Test func thumbStartsAtTheTopAndEndsAtTheBottomOfTheTrack() {
        #expect(thumb(offset: 0)?.start == 0)
        #expect(thumb(offset: 100)?.start == 50)
    }

    @Test func thumbPositionIsHalfwayAtHalfwayScroll() {
        #expect(thumb(offset: 50)?.start == 25)
    }

    @Test func offsetsOutsideTheRangeAreClampedForThePosition() {
        #expect(thumb(offset: -20)?.start == 0)
        #expect(thumb(offset: 500)?.start == 50)
    }

    @Test func thumbNeverShrinksBelowTheMinimumLength() {
        let short = thumb(content: 10_000, viewport: 100, minLength: 24)
        #expect(short?.length == 24)
    }

    @Test func thumbIsNoLongerThanTheTrack() {
        let track = thumb(content: 200, viewport: 100, track: 10, minLength: 24)
        #expect(track?.length == 10)
    }

    @Test func noThumbForAnEmptyTrackOrViewport() {
        #expect(thumb(track: 0) == nil)
        #expect(thumb(viewport: 0) == nil)
    }
}

@Suite("Scrollbar render object (E14-S2-T5)")
@MainActor
struct RenderScrollbarTests {
    // Loose constraints: the bar chooses its own width (8) and takes the given height.
    private let loose = BoxConstraints(minWidth: 0, maxWidth: 200, minHeight: 0, maxHeight: 100)

    @Test func scrollbarIsThinAndFillsTheHeightItIsGiven() {
        let bar = RenderScrollbar()
        _ = layoutRoot(bar, loose)

        #expect(bar.size == Size(width: 8, height: 100))
    }

    @Test func settingAControllerLaysOutTheSameWay() {
        let controller = ScrollController()
        let bar = RenderScrollbar(controller: controller)
        _ = layoutRoot(bar, loose)

        #expect(bar.controller === controller)
        #expect(bar.size.height == 100)
    }
}
