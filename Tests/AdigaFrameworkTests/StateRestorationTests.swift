import AdigaFoundation
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Foundation
import Testing

@testable import AdigaFramework

@MainActor
private final class CounterProbe {
    var bump: (@MainActor () -> Void)?
    var shown: [Int] = []
    var names: [String] = []
}

private struct Opaque {
    var value = 7
}

private struct Counter: ComponentWidget {
    var key: Key?
    let probe: CounterProbe
    @State var count = 0
    @State var name = "start"
    @State var scratch = Opaque()

    func initState(context: any BuildContext) {
        probe.bump = {
            count += 1
            name = "bumped \(count)"
            scratch.value += 1
        }
    }

    func build(context: any BuildContext) -> any Widget {
        probe.shown.append(count)
        probe.names.append(name)
        return SizedBox(width: 10, height: 10)
    }
}

@Suite("State restoration (hot reload that keeps state)")
@MainActor
struct StateRestorationTests {
    private func start(_ probe: CounterProbe, saved: [String: Data]? = nil) -> AppRuntime {
        let runtime = runApp(
            Counter(probe: probe), host: HeadlessPlatform(), surface: HeadlessSurface(width: 100, height: 100),
            backend: SoftwareBackend())
        if let saved {
            runtime.buildOwner.restoration = StateRestoration(saved: saved)
        }
        _ = runtime.pumpFrame()
        return runtime
    }

    @Test func onlyCodableStateIsSaved() {
        let probe = CounterProbe()
        let runtime = start(probe)
        probe.bump?()
        _ = runtime.pumpFrame()

        let snapshot = runtime.stateSnapshot()
        #expect(snapshot.count == 2)
        let values = snapshot.values.compactMap { String(data: $0, encoding: .utf8) }.sorted()
        #expect(values == ["\"bumped 1\"", "1"])
        runtime.stop()
    }

    @Test func aRestartedAppGetsTheSavedValuesBack() {
        let first = CounterProbe()
        let before = start(first)
        first.bump?()
        first.bump?()
        _ = before.pumpFrame()
        let snapshot = before.stateSnapshot()
        before.stop()

        let second = CounterProbe()
        let after = start(second, saved: snapshot)
        #expect(second.shown.first == 2)
        #expect(second.names.first == "bumped 2")
        after.stop()
    }

    @Test func stateWithoutASavedValueStartsFresh() {
        let probe = CounterProbe()
        let runtime = start(probe, saved: ["Nothing/Here#0": Data("5".utf8)])
        #expect(probe.shown.first == 0)
        #expect(probe.names.first == "start")
        runtime.stop()
    }

    @Test func aSavedValueThatNoLongerDecodesIsDropped() {
        let first = CounterProbe()
        let before = start(first)
        let snapshot = before.stateSnapshot()
        before.stop()
        // The count was an Int when saved; pretend the code changed it to a string.
        let broken = snapshot.mapValues { _ in Data("\"not a number\"".utf8) }

        let second = CounterProbe()
        let after = start(second, saved: broken)
        #expect(second.shown.first == 0)
        #expect(second.names.first == "not a number")
        after.stop()
    }

    @Test func theFileFormatRoundTripsAndToleratesDamage() {
        let values = ["A#0": Data("1".utf8), "B#1": Data("\"x\"".utf8)]
        let data = StateRestoration.encode(values)
        #expect(data != nil)
        #expect(StateRestoration.decode(data ?? Data()).saved == values)
        #expect(StateRestoration.decode(Data("not json".utf8)).saved.isEmpty)
        #expect(StateRestoration.encode(values) == data)
    }
}
