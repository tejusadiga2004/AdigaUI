import AdigaFoundation
import AdigaSoftware
import AdigaTesting
import Testing
@testable import AdigaFramework

/// Holds which lazy-list rows the builder has been asked for. Main actor only.
@MainActor
private final class BuildRecorder {
    var built = Set<Int>()
}

@Suite("Sliver child range (E14-S3-T1)")
struct SliverChildRangeTests {
    @Test func atTheTopOnlyTheRowsInTheViewportAndOneMoreAreBuilt() {
        // 40-point rows in a 100-point viewport: rows 0, 1 and 2 overlap; one cache row is added after.
        let range = SliverChildRange.visible(
            scrollOffset: 0, viewportExtent: 100, itemExtent: 40, itemCount: 1000)
        #expect(range == 0..<4)
    }

    @Test func aScrolledListBuildsTheRowsUnderTheWindow() {
        let range = SliverChildRange.visible(
            scrollOffset: 400, viewportExtent: 100, itemExtent: 40, itemCount: 1000)
        // Rows 10 to 12 overlap the window (offset 400, 100 points); one cache row on each side gives 9..<14.
        #expect(range == 9..<14)
    }

    @Test func rangeIsCappedAtTheItemCount() {
        let range = SliverChildRange.visible(
            scrollOffset: 9_000, viewportExtent: 100, itemExtent: 40, itemCount: 10)
        #expect(range == 9..<10)
    }

    @Test func noRowsForAnEmptyListOrAZeroExtent() {
        let empty = SliverChildRange.visible(scrollOffset: 0, viewportExtent: 100, itemExtent: 40, itemCount: 0)
        let zeroExtent = SliverChildRange.visible(scrollOffset: 0, viewportExtent: 100, itemExtent: 0, itemCount: 10)
        #expect(empty == 0..<0)
        #expect(zeroExtent == 0..<0)
    }

    @Test func beforeLayoutTheFallbackWindowIsUsed() {
        let range = SliverChildRange.visible(
            scrollOffset: 0, viewportExtent: 0, itemExtent: 40, itemCount: 1000, fallbackItems: 50)
        // 50 rows of 40 points cover 0...2000; the last row index is 50, plus one cache row: 0..<52.
        #expect(range == 0..<52)
    }
}

@Suite("Scroll views on screen (E14-S3-T3, T1)")
@MainActor
struct ScrollViewScreenTests {
    private let red = Color(value: 0xFFFF_0000)
    private let green = Color(value: 0xFF00_FF00)

    @Test func scrollingMovesTheRowsOnScreen() {
        let controller = ScrollController()
        let rows: [any Widget] = (0..<4).map { index in
            SizedBox(height: 40, child: ColoredBox(color: index % 2 == 0 ? red : green))
        }
        let app = ScrollView(controller: controller, showsScrollbar: false, slivers: [SliverList(children: rows)])
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())

        let first = runtime.pumpFrame()
        #expect(first?.color(x: 5, y: 5) == red)
        #expect(first?.color(x: 5, y: 45) == green)

        controller.scrollBy(40)
        let second = runtime.pumpFrame()
        #expect(second?.color(x: 5, y: 5) == green)
        runtime.stop()
    }

    @Test func aLazyListBuildsOnlyTheRowsNearTheViewport() {
        let controller = ScrollController()
        let recorder = BuildRecorder()
        let list = ListView.builder(controller: controller, itemExtent: 40, itemCount: 1000) { index in
            recorder.built.insert(index)
            let color = index % 2 == 0 ? Color(value: 0xFFFF_0000) : Color(value: 0xFF00_FF00)
            return SizedBox(height: 40, child: ColoredBox(color: color))
        }
        let runtime = runApp(
            list, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        #expect(recorder.built.contains(0))
        #expect(recorder.built.count < 1000)

        // Scroll to row 500: the window moves there and that row is built.
        controller.scrollBy(20_000)
        _ = runtime.pumpFrame()
        #expect(recorder.built.contains(500))
        runtime.stop()
    }
}
