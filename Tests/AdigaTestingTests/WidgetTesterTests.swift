import AdigaFramework
import AdigaTesting
import Testing

/// A counter the tests' tap handlers write to.
@MainActor
private final class TapCount {
    var value = 0
}

@MainActor
@Suite struct WidgetTesterTests {
    @Test func findsWidgetsByTypeTextAndKey() {
        let tester = WidgetTester(Column {
            Text("Title")
            Text("Body").id("body")
        })
        #expect(tester.find(Text.self).count == 2)
        #expect(tester.find(text: "Title").count == 1)
        #expect(tester.find(text: "Missing").isEmpty)
        #expect(tester.find(key: Key.value("body")).count == 1)
    }

    @Test func tappingAWidgetRunsItsHandler() throws {
        let taps = TapCount()
        let tester = WidgetTester(Text("Add").onTap { taps.value += 1 })
        let add = try #require(tester.find(text: "Add").first)
        #expect(tester.tap(add))
        #expect(taps.value == 1)
        #expect(tester.tap(add))
        #expect(taps.value == 2)
    }

    @Test func pumpWidgetReplacesTheTree() {
        let tester = WidgetTester(Text("First"))
        #expect(tester.find(text: "First").count == 1)
        tester.pumpWidget(Text("Second"))
        #expect(tester.find(text: "First").isEmpty)
        #expect(tester.find(text: "Second").count == 1)
    }
}
