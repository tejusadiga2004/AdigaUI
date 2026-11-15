import AdigaFoundation
import AdigaPlatform
import Testing

@testable import AdigaFramework

/// Records builds and holds the write action captured by the most recent build.
@MainActor
private final class StateProbe {
    var builds = 0
    var increment: (() -> Void)?
}

/// Runs the write action that the latest build captured, if any.
@MainActor
private func fire(_ probe: StateProbe) {
    probe.increment?()
}

/// Counter whose count is `@State`. Builds a leaf tagged with `count + offset`.
@MainActor
private struct Counter: ComponentWidget {
    var offset: Int
    let probe: StateProbe
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        probe.builds += 1
        probe.increment = { count += 1 }
        return LeafWidget(tag: count + offset)
    }
}

/// Parent component that rebuilds a `Counter` with its own fields, so tests can send new widget values.
@MainActor
private struct CounterParent: ComponentWidget {
    let probe: StateProbe
    var offset: Int = 0
    var initial: Int = 0

    func build(context: any BuildContext) -> any Widget {
        Counter(offset: offset, probe: probe, count: initial)
    }
}

/// Observable model with one `@Observed` property.
@MainActor
private final class CounterModel: ObservableModel {
    let changeNotifier = ChangeNotifier()
    @Observed var count = 0
}

/// Component that reads a model during build.
@MainActor
private struct ModelReader: ComponentWidget {
    let model: CounterModel

    func build(context: any BuildContext) -> any Widget {
        LeafWidget(tag: model.count)
    }
}

/// Drives frames with a fake vsync, with a `BuildOwner` attached.
@MainActor
private final class StateOwnerHarness {
    let vsync = SchedulingFakeVsync()
    let loop = ManualRunLoop()
    let owner: BuildOwner
    private var frameTime = Duration.zero

    init() {
        let scheduler = FrameScheduler(vsync: vsync, runLoop: loop, clock: FakeClock())
        owner = BuildOwner(scheduler: scheduler)
    }

    func runFrame() {
        frameTime += .milliseconds(16)
        vsync.fire(at: frameTime)
        loop.advance(by: .zero)
    }
}

@Suite @MainActor struct StateWidgetTests {
    @Test func stateReadsInitialValueAndWriteUpdatesStorage() throws {
        let harness = StateOwnerHarness()
        let probe = StateProbe()
        let element = Counter(offset: 0, probe: probe).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)
        let child = try #require((element as? ComponentElement)?.child)
        #expect(testRenderObject(of: child)?.tag == 0)

        fire(probe)
        #expect(element.dirty)
        #expect(harness.vsync.requestCount == 1)
        #expect(probe.builds == 1)

        harness.runFrame()
        #expect(probe.builds == 2)
        #expect(!element.dirty)
        #expect(testRenderObject(of: child)?.tag == 1)
    }

    @Test func writesBeforeNextFrameCoalesceIntoOneRebuild() throws {
        let harness = StateOwnerHarness()
        let probe = StateProbe()
        let element = Counter(offset: 0, probe: probe).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)
        let increment = try #require(probe.increment)

        increment()
        increment()
        increment()
        #expect(harness.vsync.requestCount == 1)

        harness.runFrame()
        #expect(probe.builds == 2)
        let child = try #require((element as? ComponentElement)?.child)
        #expect(testRenderObject(of: child)?.tag == 3)
    }

    @Test func stateSurvivesParentRebuildWithNewWidgetValue() throws {
        let harness = StateOwnerHarness()
        let probe = StateProbe()
        let parent = CounterParent(probe: probe).createElement()
        parent.mount(parent: nil, slot: nil, owner: harness.owner)
        let childElement = try #require((parent as? ComponentElement)?.child)
        fire(probe)
        fire(probe)

        // The parent builds a new Counter value with offset 5 and count left at its default.
        parent.update(CounterParent(probe: probe, offset: 5))
        let child = try #require((parent as? ComponentElement)?.child)
        #expect(child === childElement)
        #expect(testRenderObject(of: (child as? ComponentElement)?.child)?.tag == 7)

        // Writes made through a closure from the old build still reach the persistent storage.
        harness.runFrame()
        fire(probe)
        harness.runFrame()
        #expect(testRenderObject(of: (child as? ComponentElement)?.child)?.tag == 8)
    }

    @Test func initialValueAppliesOnlyOnFirstMount() throws {
        let harness = StateOwnerHarness()
        let probe = StateProbe()
        let parent = CounterParent(probe: probe, initial: 7).createElement()
        parent.mount(parent: nil, slot: nil, owner: harness.owner)
        let child = try #require((parent as? ComponentElement)?.child)
        let leaf = { testRenderObject(of: (child as? ComponentElement)?.child) }
        #expect(leaf()?.tag == 7)

        fire(probe)
        harness.runFrame()
        #expect(leaf()?.tag == 8)

        // The parent again passes initial value 7. The element keeps its stored 8.
        parent.update(CounterParent(probe: probe, initial: 7))
        #expect(leaf()?.tag == 8)
    }

    @Test func observedWriteNotifiesListeners() {
        let model = CounterModel()
        var notifications = 0
        model.changeNotifier.addListener { notifications += 1 }

        model.count = 4
        #expect(model.count == 4)
        #expect(notifications == 1)
    }

    @Test func elementThatReadModelIsRebuiltWhenModelChanges() throws {
        let harness = StateOwnerHarness()
        let model = CounterModel()
        let element = ModelReader(model: model).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)
        let leaf = { testRenderObject(of: (element as? ComponentElement)?.child) }
        #expect(leaf()?.tag == 0)

        model.count = 3
        #expect(element.dirty)
        harness.runFrame()
        #expect(leaf()?.tag == 3)
        #expect(!element.dirty)
    }

    @Test func noRebuildAfterUnmount() throws {
        let harness = StateOwnerHarness()
        let model = CounterModel()
        let element = ModelReader(model: model).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)
        element.unmount()

        model.count = 1
        #expect(!element.dirty)
        #expect(harness.vsync.requestCount == 0)
        harness.runFrame()
        #expect(testRenderObject(of: (element as? ComponentElement)?.child) == nil)

        let probe = StateProbe()
        let counter = Counter(offset: 0, probe: probe).createElement()
        counter.mount(parent: nil, slot: nil, owner: harness.owner)
        let increment = try #require(probe.increment)
        counter.unmount()
        increment()
        #expect(!counter.dirty)
    }

    @Test func noObserverLeftAfterUnmount() {
        let harness = StateOwnerHarness()
        let model = CounterModel()
        let element = ModelReader(model: model).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)
        #expect(model.changeNotifier.hasListeners)

        element.unmount()
        #expect(!model.changeNotifier.hasListeners)
    }

    @Test func unmountedElementIsReleasedWithoutRetainCycle() {
        let harness = StateOwnerHarness()
        let model = CounterModel()
        weak var released: Element?
        do {
            let element = ModelReader(model: model).createElement()
            element.mount(parent: nil, slot: nil, owner: harness.owner)
            released = element
            element.unmount()
        }
        #expect(released == nil)
        #expect(!model.changeNotifier.hasListeners)
    }

    @Test func modelSubscriptionFollowsWidgetUpdate() {
        let harness = StateOwnerHarness()
        let first = CounterModel()
        let second = CounterModel()
        let element = ModelReader(model: first).createElement()
        element.mount(parent: nil, slot: nil, owner: harness.owner)

        element.update(ModelReader(model: second))
        #expect(!first.changeNotifier.hasListeners)
        #expect(second.changeNotifier.hasListeners)

        first.count = 9
        #expect(!element.dirty)
        second.count = 2
        #expect(element.dirty)
        harness.runFrame()
        #expect(testRenderObject(of: (element as? ComponentElement)?.child)?.tag == 2)
    }
}
