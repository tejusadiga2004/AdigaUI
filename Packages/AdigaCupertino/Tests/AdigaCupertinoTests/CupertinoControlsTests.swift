import Adiga
@testable import AdigaCupertino
import AdigaTesting
import Testing

/// Records what a control reported.
@MainActor
private final class Reports {
    var taps = 0
    var value: Bool?
}

@MainActor
@Suite struct CupertinoControlsTests {
    @Test func plainButtonLabelIsThemePrimary() throws {
        let tester = WidgetTester(CupertinoButton("Done", style: .plain, onPressed: {}))
        let label = try #require(tester.find(text: "Done").first)
        let text = try #require(label.widget as? Text)
        #expect(text.style?.color == CupertinoColors.systemBlue)
    }

    @Test func filledButtonLabelIsWhite() throws {
        let tester = WidgetTester(CupertinoButton("Save", style: .filled, onPressed: {}))
        let label = try #require(tester.find(text: "Save").first)
        let text = try #require(label.widget as? Text)
        #expect(text.style?.color == CupertinoColors.white)
    }

    @Test func tappingAButtonRunsItsAction() throws {
        let reports = Reports()
        let tester = WidgetTester(CupertinoButton("Done", onPressed: { reports.taps += 1 }))
        let done = try #require(tester.find(text: "Done").first)
        #expect(tester.tap(done))
        #expect(reports.taps == 1)
    }

    @Test func tappingTheSwitchReportsTheOppositeValue() throws {
        let reports = Reports()
        let tester = WidgetTester(CupertinoSwitch(value: false, onChanged: { reports.value = $0 }))
        let toggle = try #require(tester.find(CupertinoSwitch.self).first)
        #expect(tester.tap(toggle))
        #expect(reports.value == true)
    }

    @Test func aSwitchWithoutAHandlerReportsNothing() throws {
        let reports = Reports()
        let tester = WidgetTester(CupertinoSwitch(value: true))
        let toggle = try #require(tester.find(CupertinoSwitch.self).first)
        tester.tap(toggle)
        #expect(reports.value == nil)
    }
}
