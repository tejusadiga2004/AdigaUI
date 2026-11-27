import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Counts how many times each row's element was created, which is how often its state was lost.
@MainActor
private final class MountCounts {
    var byIndex: [Int: Int] = [:]
    var disposed: [Int: Int] = [:]
}

/// Shows or hides the list, so the test can take the whole list out of the tree.
@MainActor
private final class ListToggle: ChangeNotifier {
    var showsList = true

    func set(_ shows: Bool) {
        showsList = shows
        notifyListeners()
    }
}

/// A row whose `initState` runs once per mount, so a row that keeps its element is counted once.
private struct CountingRow: ComponentWidget {
    let index: Int
    let counts: MountCounts

    func initState(context: any BuildContext) {
        counts.byIndex[index, default: 0] += 1
    }

    func dispose(context: any BuildContext) {
        counts.disposed[index, default: 0] += 1
    }

    func build(context: any BuildContext) -> any Widget {
        ColoredBox(color: Color(value: 0xFF00_FF00))
    }
}

/// A 60-row list of 20-point rows in a 100-point window. Offset 0 builds rows 0 to 6; offset 400 builds rows 19 to 26.
@MainActor
private func makeList(
    controller: ScrollController, counts: MountCounts, keepAlive: KeepAliveCache?
) -> (any Widget) {
    ListView.builder(
        controller: controller, itemExtent: 20, itemCount: 60, keepAlive: keepAlive
    ) { index in
        CountingRow(index: index, counts: counts)
    }
}

@Suite @MainActor struct KeepAliveTests {
    @Test func withoutACacheARowRemountsWhenItReturns() {
        let controller = ScrollController()
        let counts = MountCounts()
        let runtime = runApp(
            makeList(controller: controller, counts: counts, keepAlive: nil),
            host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        #expect(counts.byIndex[0] == 1)

        controller.jumpTo(400)
        _ = runtime.pumpFrame()
        controller.jumpTo(0)
        _ = runtime.pumpFrame()
        #expect(counts.byIndex[0] == 2)
        runtime.stop()
    }

    @Test func aCachedRowKeepsItsStateWhenItReturns() {
        let controller = ScrollController()
        let counts = MountCounts()
        let cache = KeepAliveCache(capacity: 10)
        let runtime = runApp(
            makeList(controller: controller, counts: counts, keepAlive: cache),
            host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        controller.jumpTo(400)
        _ = runtime.pumpFrame()
        controller.jumpTo(0)
        _ = runtime.pumpFrame()
        #expect(counts.byIndex[0] == 1)
        #expect(counts.byIndex[3] == 1)
        runtime.stop()
    }

    @Test func theCapReleasesTheOldestRows() {
        let controller = ScrollController()
        let counts = MountCounts()
        let cache = KeepAliveCache(capacity: 2)
        let runtime = runApp(
            makeList(controller: controller, counts: counts, keepAlive: cache),
            host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        // Rows 0 to 6 leave the window; only the two most recent (5 and 6) fit under the cap of 2.
        controller.jumpTo(400)
        _ = runtime.pumpFrame()
        controller.jumpTo(0)
        _ = runtime.pumpFrame()
        #expect(counts.byIndex[0] == 2)
        #expect(counts.byIndex[5] == 1)
        #expect(counts.byIndex[6] == 1)
        runtime.stop()
    }

    @Test func removingTheListDisposesTheRowsItKept() {
        let controller = ScrollController()
        let counts = MountCounts()
        let cache = KeepAliveCache(capacity: 10)
        let toggle = ListToggle()
        let root = ListenableBuilder(listenable: toggle) { _ in
            toggle.showsList
                ? makeList(controller: controller, counts: counts, keepAlive: cache)
                : ColoredBox(color: Color(value: 0xFF00_0000))
        }
        let runtime = runApp(
            root, host: HeadlessPlatform(), surface: HeadlessSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        // Rows 0 to 6 scroll out and are kept, so they are not disposed yet.
        controller.jumpTo(400)
        _ = runtime.pumpFrame()
        #expect(counts.disposed[0] == nil)

        // Removing the list releases the kept rows, which disposes them.
        toggle.set(false)
        _ = runtime.pumpFrame()
        #expect(counts.disposed[0] == 1)
        #expect(counts.disposed[6] == 1)
        runtime.stop()
    }
}
