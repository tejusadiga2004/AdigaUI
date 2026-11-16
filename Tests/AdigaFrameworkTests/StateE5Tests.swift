import AdigaFoundation
import AdigaPlatform
import Testing

@testable import AdigaFramework

@MainActor
private func makeOwner() -> BuildOwner {
    BuildOwner(scheduler: FrameScheduler(vsync: SchedulingFakeVsync(), runLoop: ManualRunLoop(), clock: FakeClock()))
}

/// The tag of the first test render object under `element`, depth first.
@MainActor
private func firstTag(_ element: Element) -> Int? {
    if let object = (element as? RenderObjectElement)?.renderObject as? TestRenderObject {
        return object.tag
    }
    var found: Int?
    element.visitChildren { child in
        if found == nil {
            found = firstTag(child)
        }
    }
    return found
}

/// What the lifecycle and binding tests observe.
@MainActor
private final class Probe {
    var inits = 0
    var disposes = 0
    var seenCount: Int?
    var binding: Binding<Int>?
    var seenAccent: Color?
    var builds = 0
}

/// Counts its lifecycle calls, and writes `@State` from `initState`.
@MainActor
private struct Lifecycle: ComponentWidget {
    let probe: Probe
    @State var count = 0

    func initState(context: any BuildContext) {
        probe.inits += 1
        count = 7
    }

    func dispose(context: any BuildContext) {
        probe.disposes += 1
    }

    func build(context: any BuildContext) -> any Widget {
        probe.builds += 1
        probe.seenCount = count
        return LeafWidget(tag: count)
    }
}

/// Passes `$count` out through the probe, so the test can write to it.
@MainActor
private struct Bound: ComponentWidget {
    let probe: Probe
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        probe.binding = $count
        probe.seenCount = count
        return LeafWidget(tag: count)
    }
}

/// Model with an observed count, like an app's view model.
@MainActor
private final class TallyModel: ObservableModel {
    let changeNotifier = ChangeNotifier()
    @Observed var count = 0
}

private struct AccentKey: EnvironmentKey {
    static let defaultValue = Color.black
}

extension EnvironmentValues {
    fileprivate var accent: Color {
        get { self[AccentKey.self] }
        set { self[AccentKey.self] = newValue }
    }
}

private let red = Color(value: 0xFFFF_0000)
private let green = Color(value: 0xFF00_FF00)

/// Reads the environment accent during build.
@MainActor
private struct AccentReader: ComponentWidget {
    let probe: Probe
    @Environment(\.accent) var accent

    func build(context: any BuildContext) -> any Widget {
        probe.builds += 1
        probe.seenAccent = accent
        return LeafWidget(tag: 0)
    }
}

@MainActor
@Suite struct StateE5Tests {
    // MARK: E5-S2-T5 lifecycle

    @Test func initStateRunsOnceBeforeTheFirstBuildAndCanWriteState() {
        let probe = Probe()
        let root = Lifecycle(probe: probe).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())

        #expect(probe.inits == 1)
        #expect(probe.seenCount == 7)
        #expect(firstTag(root) == 7)
    }

    @Test func disposeRunsOnUnmountAndNotOnUpdate() {
        let probe = Probe()
        let root = Lifecycle(probe: probe).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())

        root.update(Lifecycle(probe: probe))
        #expect(probe.inits == 1)
        #expect(probe.disposes == 0)

        root.unmount()
        #expect(probe.disposes == 1)
    }

    // MARK: E5-S2-T4 bindings

    @Test func dollarValueBindingReadsAndWritesTheState() {
        let probe = Probe()
        let owner = makeOwner()
        let root = Bound(probe: probe).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(probe.seenCount == 0)

        probe.binding?.wrappedValue = 5
        owner.buildScope()

        #expect(probe.seenCount == 5)
        #expect(firstTag(root) == 5)
    }

    @Test func constantBindingIgnoresWrites() {
        let binding = Binding.constant(3)
        binding.wrappedValue = 9
        #expect(binding.wrappedValue == 3)
    }

    // MARK: E5-S3-T2 observation

    @Test func observationBuilderRebuildsWhenTheModelChanges() {
        let model = TallyModel()
        let owner = makeOwner()
        let root = ObservationBuilder(model: model) { _ in
            LeafWidget(tag: model.count)
        }.createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        #expect(firstTag(root) == 0)

        model.count = 4
        owner.buildScope()

        #expect(firstTag(root) == 4)
    }

    // MARK: E5-S4 environment

    @Test func environmentReadsTheNearestScopeAndFallsBackToTheDefault() {
        let probe = Probe()
        var values = EnvironmentValues()
        values.accent = red
        let root = EnvironmentScope(values: values, child: AccentReader(probe: probe)).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        #expect(probe.seenAccent == red)

        let bare = AccentReader(probe: probe).createElement()
        bare.mount(parent: nil, slot: nil, owner: makeOwner())
        #expect(probe.seenAccent == Color.black)
    }

    @Test func environmentReadOutsideAMountedElementReturnsTheDefault() {
        let reader = AccentReader(probe: Probe())
        #expect(reader.accent == Color.black)
    }

    @Test func nestedEnvironmentScopeReplacesTheOuterValues() {
        let probe = Probe()
        var outer = EnvironmentValues()
        outer.accent = red
        let root = EnvironmentScope(
            values: outer,
            child: EnvironmentScope(values: EnvironmentValues(), child: AccentReader(probe: probe))
        ).createElement()
        root.mount(parent: nil, slot: nil, owner: makeOwner())
        // The inner scope sets no accent, so the reader gets the key default and not the outer red.
        #expect(probe.seenAccent == Color.black)
    }

    @Test func changedEnvironmentValueRebuildsReaders() {
        let probe = Probe()
        var first = EnvironmentValues()
        first.accent = red
        let owner = makeOwner()
        let root = EnvironmentScope(values: first, child: AccentReader(probe: probe)).createElement()
        root.mount(parent: nil, slot: nil, owner: owner)
        let buildsBefore = probe.builds

        var second = EnvironmentValues()
        second.accent = green
        root.update(EnvironmentScope(values: second, child: AccentReader(probe: probe)))
        owner.buildScope()

        #expect(probe.seenAccent == green)
        #expect(probe.builds > buildsBefore)
    }

    @Test func environmentValuesCompareByContent() {
        var a = EnvironmentValues()
        var b = EnvironmentValues()
        #expect(a == b)
        a.accent = red
        #expect(a != b)
        b.accent = red
        #expect(a == b)
    }
}
