import AdigaFoundation
import AdigaPlatform
import Testing

@testable import AdigaFramework

/// Records build calls by component name, in order.
@MainActor
private final class OwnerBuildLog {
    var entries: [String] = []

    func count(_ name: String) -> Int {
        entries.filter { $0 == name }.count
    }
}

/// Component that logs each build under `name` and builds `inner` (or a leaf).
@MainActor
private struct OwnerProbe: ComponentWidget {
    let name: String
    let log: OwnerBuildLog
    var inner: (any Widget)? = nil

    func build(context: any BuildContext) -> any Widget {
        log.entries.append(name)
        return inner ?? LeafWidget(tag: 0)
    }
}

/// Flag set by a test frame callback, so it fires only once.
@MainActor
private final class OwnerOnceFlag {
    var fired = false
}

/// A scheduler driven by a fake vsync, with a `BuildOwner` attached.
@MainActor
private final class OwnerHarness {
    let vsync = SchedulingFakeVsync()
    let loop = ManualRunLoop()
    let scheduler: FrameScheduler
    let owner: BuildOwner
    private var frameTime = Duration.zero

    init() {
        scheduler = FrameScheduler(vsync: vsync, runLoop: loop, clock: FakeClock())
        owner = BuildOwner(scheduler: scheduler)
    }

    /// Fires the outstanding vsync at a new time and drains posted frame work.
    func runFrame() {
        frameTime += .milliseconds(16)
        vsync.fire(at: frameTime)
        loop.advance(by: .zero)
    }
}

@MainActor
private func mountProbe(_ widget: OwnerProbe, owner: BuildOwner) -> Element {
    let element = widget.createElement()
    element.mount(parent: nil, slot: nil, owner: owner)
    return element
}

@Suite @MainActor struct BuildOwnerTests {
    @Test func rebuildsParentBeforeChildAndOnlyOnce() throws {
        let harness = OwnerHarness()
        let log = OwnerBuildLog()
        let parent = mountProbe(
            OwnerProbe(name: "parent", log: log, inner: OwnerProbe(name: "child", log: log)),
            owner: harness.owner)
        log.entries = []
        let child = try #require((parent as? ComponentElement)?.child)

        // Mark the child first. Without depth ordering it would rebuild before the parent.
        child.markNeedsBuild()
        parent.markNeedsBuild()
        harness.runFrame()

        // The parent rebuilds the child in place, which clears its dirty flag, so the child builds once.
        #expect(log.entries == ["parent", "child"])
        #expect(!child.dirty)
        #expect(!harness.owner.hasDirtyElements)
    }

    @Test func dirtyChildAloneRebuildsOnlyItself() throws {
        let harness = OwnerHarness()
        let log = OwnerBuildLog()
        let parent = mountProbe(
            OwnerProbe(name: "parent", log: log, inner: OwnerProbe(name: "child", log: log)),
            owner: harness.owner)
        log.entries = []
        let child = try #require((parent as? ComponentElement)?.child)

        child.markNeedsBuild()
        harness.runFrame()

        #expect(log.entries == ["child"])
    }

    @Test func repeatedMarksShareOneFrameAndOneRebuild() {
        let harness = OwnerHarness()
        let log = OwnerBuildLog()
        let element = mountProbe(OwnerProbe(name: "root", log: log), owner: harness.owner)
        log.entries = []

        element.markNeedsBuild()
        element.markNeedsBuild()
        element.markNeedsBuild()
        #expect(harness.vsync.requestCount == 1)

        harness.runFrame()
        #expect(log.count("root") == 1)
    }

    @Test func rebuildDuringFrameSchedulesAnotherFrame() {
        let harness = OwnerHarness()
        let log = OwnerBuildLog()
        let element = mountProbe(OwnerProbe(name: "root", log: log), owner: harness.owner)
        log.entries = []

        // Runs after the owner's build callback in the same frame, and marks the element dirty again.
        let flag = OwnerOnceFlag()
        harness.scheduler.addPersistentFrameCallback { _ in
            if !flag.fired {
                flag.fired = true
                element.markNeedsBuild()
            }
        }

        element.markNeedsBuild()
        harness.runFrame()
        #expect(log.count("root") == 1)
        #expect(harness.scheduler.hasScheduledFrame)
        #expect(harness.vsync.requestCount == 2)

        harness.runFrame()
        #expect(log.count("root") == 2)
        #expect(!harness.scheduler.hasScheduledFrame)
    }

    @Test func unmountedDirtyElementIsSkipped() {
        let harness = OwnerHarness()
        let log = OwnerBuildLog()
        let element = mountProbe(OwnerProbe(name: "root", log: log), owner: harness.owner)
        log.entries = []

        element.markNeedsBuild()
        element.unmount()
        harness.runFrame()

        #expect(log.entries.isEmpty)
        #expect(!harness.owner.hasDirtyElements)
    }

    @Test func rootWithoutOwnerIgnoresMarkNeedsBuild() {
        let log = OwnerBuildLog()
        let element = OwnerProbe(name: "root", log: log).createElement()
        element.mount(parent: nil, slot: nil)

        element.markNeedsBuild()
        #expect(!element.dirty)
    }
}
