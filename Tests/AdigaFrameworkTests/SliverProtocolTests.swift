import AdigaFramework
import Testing

@Suite("Sliver constraints and geometry (E14-S1-T1)")
struct SliverProtocolTests {
    @Test func geometryZeroHasNoExtentAndIsConsistent() {
        let zero = SliverGeometry.zero
        #expect(zero.scrollExtent == 0)
        #expect(zero.paintExtent == 0)
        #expect(zero.layoutExtent == 0)
        #expect(zero.isConsistent)
    }

    @Test func layoutExtentDefaultsToPaintExtent() {
        let geometry = SliverGeometry(scrollExtent: 300, paintExtent: 120, maxPaintExtent: 300)
        #expect(geometry.layoutExtent == 120)
    }

    @Test func layoutExtentCanDifferFromPaintExtent() {
        let geometry = SliverGeometry(
            scrollExtent: 300, paintExtent: 120, maxPaintExtent: 300, layoutExtent: 300)
        #expect(geometry.layoutExtent == 300)
        #expect(geometry.isConsistent)
    }

    @Test func paintExtentAboveMaximumIsInconsistent() {
        let geometry = SliverGeometry(scrollExtent: 100, paintExtent: 150, maxPaintExtent: 100)
        #expect(!geometry.isConsistent)
    }

    @Test func negativeOrNonFiniteExtentsAreInconsistent() {
        #expect(!SliverGeometry(scrollExtent: -1).isConsistent)
        #expect(!SliverGeometry(scrollExtent: .infinity).isConsistent)
        #expect(!SliverGeometry(cacheExtent: -5).isConsistent)
    }

    @Test func constraintsKeepTheValuesTheViewportGivesThem() {
        let constraints = SliverConstraints(
            scrollOffset: 40,
            overlap: 8,
            remainingPaintExtent: 500,
            viewportMainAxisExtent: 640,
            crossAxisExtent: 480,
            cacheOrigin: -250,
            remainingCacheExtent: 250)
        #expect(constraints.scrollOffset == 40)
        #expect(constraints.overlap == 8)
        #expect(constraints.remainingPaintExtent == 500)
        #expect(constraints.viewportMainAxisExtent == 640)
        #expect(constraints.crossAxisExtent == 480)
        #expect(constraints.cacheOrigin == -250)
        #expect(constraints.remainingCacheExtent == 250)
    }

    @Test func constraintsDefaultOverlapAndCacheOrigin() {
        let constraints = SliverConstraints(
            scrollOffset: 0,
            remainingPaintExtent: 640,
            viewportMainAxisExtent: 640,
            crossAxisExtent: 480,
            remainingCacheExtent: 250)
        #expect(constraints.overlap == 0)
        #expect(constraints.cacheOrigin == 0)
    }
}
