// E21-S1-T1: performance measurements. They print timings and check the scenes still render.
// No budgets are enforced yet: the plan does not give numbers, so budgets are set from a measured baseline.
// Timings are only meaningful in a release build: run with `swift test -c release --filter PerformanceBenchmarkTests`.
import Adiga
import AdigaTesting
import Testing

/// Milliseconds taken by `body`.
@MainActor
private func milliseconds(_ body: () -> Void) -> Double {
    let duration = ContinuousClock().measure(body)
    return Double(duration.components.seconds) * 1000 + Double(duration.components.attoseconds) / 1e15
}

/// A counter whose button rebuilds the whole scene on every tap.
@MainActor
private struct CounterScene: ComponentWidget {
    var key: Key? = nil
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        return Column(children: [
            GestureDetector(onTap: { [self] in count += 1 }, child: Text("Tick")),
            Text("Count \(count)"),
        ])
    }
}

@MainActor
@Suite struct PerformanceBenchmarkTests {
    @Test func textListMountsAndDrawsAFrame() {
        let rows: [any Widget] = (0..<2_000).map { Text("Row \($0)") }
        var timings: [Double] = []
        for _ in 0..<5 {
            timings.append(milliseconds {
                let tester = WidgetTester(Column(children: rows))
                #expect(tester.find(text: "Row 0").count == 1)
            })
        }
        print("BENCH text-list 2000 rows, mount and first frame (ms): \(timings.map { Int($0) })")
    }

    @Test func rapidRebuildsKeepTheCountRight() {
        let tester = WidgetTester(CounterScene())
        var timings: [Double] = []
        for _ in 0..<200 {
            guard let tick = tester.find(text: "Tick").first else {
                Issue.record("the Tick button is missing")
                break
            }
            timings.append(milliseconds { _ = tester.tap(tick) })
        }
        #expect(tester.find(text: "Count 200").count == 1)
        let average = timings.reduce(0, +) / Double(timings.count)
        let worst = timings.max() ?? 0
        print("BENCH rapid rebuilds, 200 taps: average \(average) ms, worst \(worst) ms")
    }
}
