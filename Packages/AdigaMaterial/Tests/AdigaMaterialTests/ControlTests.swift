import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Testing

/// Counts taps and records the last value a control reported.
@MainActor
private final class Recorder {
    var taps = 0
    var value: Bool?
}

@MainActor
@Suite struct ControlTests {
    @Test func filledButtonPaintsItsLabelOnPrimary() throws {
        let tester = WidgetTester(MaterialButton("Save", style: .filled, onPressed: {}))
        let label = try #require(tester.find(text: "Save").first)
        let text = try #require(label.widget as? Text)
        #expect(text.style?.color == ColorScheme.light.onPrimary)
    }

    @Test func outlinedAndTextButtonsPaintTheirLabelInPrimary() throws {
        let outlined = WidgetTester(MaterialButton("Cancel", style: .outlined, onPressed: {}))
        let cancel = try #require(outlined.find(text: "Cancel").first)
        let outlinedText = try #require(cancel.widget as? Text)
        #expect(outlinedText.style?.color == ColorScheme.light.primary)

        let text = WidgetTester(MaterialButton("Skip", style: .text, onPressed: {}))
        let skip = try #require(text.find(text: "Skip").first)
        let skipText = try #require(skip.widget as? Text)
        #expect(skipText.style?.color == ColorScheme.light.primary)
    }

    @Test func tappingAButtonRunsItsAction() throws {
        let recorder = Recorder()
        let tester = WidgetTester(MaterialButton("Save", onPressed: { recorder.taps += 1 }))
        let save = try #require(tester.find(text: "Save").first)
        #expect(tester.tap(save))
        #expect(recorder.taps == 1)
    }

    @Test func aDisabledButtonIgnoresTaps() throws {
        let tester = WidgetTester(MaterialButton("Save", onPressed: nil))
        let save = try #require(tester.find(text: "Save").first)
        tester.tap(save)
        // Nothing to assert on a handler: the button has none. The check is that the tree still builds and taps are safe.
        #expect(tester.find(text: "Save").count == 1)
    }

    @Test func switchReportsTheOppositeValueWhenTapped() throws {
        let recorder = Recorder()
        let tester = WidgetTester(MaterialSwitch(value: false, label: "Wi-Fi", onChanged: { recorder.value = $0 }))
        let label = try #require(tester.find(text: "Wi-Fi").first)
        #expect(tester.tap(label))
        #expect(recorder.value == true)
    }

    @Test func checkboxReportsTheOppositeValueWhenTapped() throws {
        let recorder = Recorder()
        let tester = WidgetTester(MaterialCheckbox(checked: true, label: "Agree", onChanged: { recorder.value = $0 }))
        let label = try #require(tester.find(text: "Agree").first)
        #expect(tester.tap(label))
        #expect(recorder.value == false)
    }

    @Test func radioSelectsOnlyWhenNotAlreadySelected() throws {
        let recorder = Recorder()
        let unselected = WidgetTester(MaterialRadio(selected: false, label: "Option A", onSelected: { recorder.taps += 1 }))
        let optionA = try #require(unselected.find(text: "Option A").first)
        #expect(unselected.tap(optionA))
        #expect(recorder.taps == 1)

        let selected = WidgetTester(MaterialRadio(selected: true, label: "Option B", onSelected: { recorder.taps += 1 }))
        let optionB = try #require(selected.find(text: "Option B").first)
        selected.tap(optionB)
        #expect(recorder.taps == 1)
    }

    @Test func listTileShowsTitleAndSubtitleAndRunsItsTap() throws {
        let recorder = Recorder()
        let tester = WidgetTester(MaterialListTile("Inbox", subtitle: "3 new", onTap: { recorder.taps += 1 }))
        #expect(tester.find(text: "Inbox").count == 1)
        #expect(tester.find(text: "3 new").count == 1)
        let inbox = try #require(tester.find(text: "Inbox").first)
        #expect(tester.tap(inbox))
        #expect(recorder.taps == 1)
    }

    @Test func cardAndDividerBuildTheirChildren() {
        let card = WidgetTester(MaterialCard(child: Text("Inside")))
        #expect(card.find(text: "Inside").count == 1)
        let divider = WidgetTester(Column {
            Text("Above")
            MaterialDivider()
            Text("Below")
        })
        #expect(divider.find(text: "Above").count == 1)
        #expect(divider.find(text: "Below").count == 1)
    }
}
