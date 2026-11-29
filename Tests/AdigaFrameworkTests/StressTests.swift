// E21-S1-T3: stress tests. Each one checks the result is right after a large or repeated load. They assert on what
// is drawn and counted, not on time (timings are in PerformanceBenchmarkTests).
import Adiga
import AdigaTesting
import Testing

/// A counter whose button rebuilds the scene on every tap.
@MainActor
private struct StressCounter: ComponentWidget {
    var key: Key? = nil
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        Column(children: [
            GestureDetector(onTap: { [self] in count += 1 }, child: Text("Tick")),
            Text("Count \(count)"),
        ])
    }
}

/// Wraps `inner` in `depth` nested paddings.
@MainActor
private func nested(_ depth: Int, _ inner: any Widget) -> any Widget {
    depth == 0 ? inner : Padding(padding: EdgeInsets.all(1), child: nested(depth - 1, inner))
}

@MainActor
@Suite struct StressTests {
    @Test func aLargeListShowsItsFirstAndLastRows() {
        let rows: [any Widget] = (0..<5_000).map { Text("Row \($0)") }
        let tester = WidgetTester(Column(children: rows))
        #expect(tester.find(text: "Row 0").count == 1)
        #expect(tester.find(text: "Row 4999").count == 1)
    }

    @Test func deepNestingStillMountsTheInnermostWidget() {
        let tester = WidgetTester(nested(200, Text("Deepest")))
        #expect(tester.find(text: "Deepest").count == 1)
    }

    @Test func aThousandRapidRebuildsEndWithTheRightCount() {
        let tester = WidgetTester(StressCounter())
        for _ in 0..<1_000 {
            guard let tick = tester.find(text: "Tick").first else {
                Issue.record("the Tick button went missing during the stress run")
                return
            }
            _ = tester.tap(tick)
        }
        #expect(tester.find(text: "Count 1000").count == 1)
        #expect(tester.find(text: "Count 999").isEmpty)
    }
}
