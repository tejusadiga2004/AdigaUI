import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

/// Records the index a control reported last.
@MainActor
private final class Pick {
    var index: Int?
}

@MainActor
@Suite struct TabsTooltipDropdownTests {
    @Test func tabsShowOnlyTheSelectedBody() {
        let tester = WidgetTester(MaterialTabs(
            labels: ["A", "B"], selected: 0, bodies: [Text("Body A"), Text("Body B")]))
        #expect(tester.find(text: "Body A").count == 1)
        #expect(tester.find(text: "Body B").isEmpty)
    }

    @Test func tappingATabReportsItsIndex() throws {
        let pick = Pick()
        let tester = WidgetTester(MaterialTabs(
            labels: ["A", "B"], selected: 0, bodies: [Text("Body A"), Text("Body B")],
            onSelected: { pick.index = $0 }))
        let second = try #require(tester.find(text: "B").first)
        #expect(tester.tap(second))
        #expect(pick.index == 1)
    }

    @Test func aSelectedIndexOutOfRangeIsClamped() {
        let tester = WidgetTester(MaterialTabs(labels: ["Only"], selected: 5, bodies: [Text("Last body")]))
        #expect(tester.find(text: "Last body").count == 1)
    }

    @Test func tooltipShowsWhileTheCursorIsOverIt() {
        let tester = WidgetTester(MaterialTooltip(message: "Save the file", waitDuration: .zero, child: Text("Save")))
        #expect(tester.find(text: "Save the file").isEmpty)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 2, dy: 2)))
        tester.pump()
        #expect(tester.find(text: "Save the file").count == 1)
    }

    @Test func dropdownOpensAndReportsThePickedOption() throws {
        let pick = Pick()
        let tester = WidgetTester(MaterialDropdown(
            options: ["Red", "Blue"], selected: nil, placeholder: "Colour",
            onChanged: { pick.index = $0 }))
        #expect(tester.find(text: "Red").isEmpty)

        let header = try #require(tester.find(text: "Colour").first)
        #expect(tester.tap(header))
        #expect(tester.find(text: "Red").count == 1)

        let blue = try #require(tester.find(text: "Blue").first)
        #expect(tester.tap(blue))
        #expect(pick.index == 1)
        #expect(tester.find(text: "Blue").isEmpty)
    }
}
