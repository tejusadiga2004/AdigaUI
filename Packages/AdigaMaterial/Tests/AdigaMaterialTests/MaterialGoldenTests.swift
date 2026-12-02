import Adiga
@testable import AdigaMaterial
import AdigaTesting
import Foundation
import Testing

/// Compares what `app` paints in a `width` by `height` window with `Goldens/<name>.rgba` beside this file. Regenerate with
/// `ADIGA_UPDATE_GOLDENS=1`.
@MainActor
private func assertGolden(
    _ app: any Widget, _ name: String, width: Int = 260, height: Int = 150, file: String = #filePath
) {
    let tester = WidgetTester(app, width: width, height: height)
    guard let frame = tester.pump() else {
        Issue.record("No frame for '\(name)'")
        return
    }
    let directory = URL(fileURLWithPath: file).deletingLastPathComponent().appendingPathComponent("Goldens").path
    do {
        switch try Golden.check(frame, name: name, directory: directory, tolerance: GoldenTolerance()) {
        case .matched, .updated:
            break
        case .missing(let actual):
            Issue.record("No golden for '\(name)' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
        case .mismatched(let expected, let actual, let ratio):
            Issue.record("Golden '\(name)' changed: expected \(expected), got \(actual), \(ratio) of pixels differ.")
        }
    } catch {
        Issue.record("Golden check for '\(name)' threw: \(error)")
    }
}

/// The widget on the theme's surface, light or dark, with a margin.
@MainActor
private func themed(_ dark: Bool, _ content: any Widget) -> any Widget {
    let scheme: ColorScheme = dark ? .dark : .light
    return MaterialTheme(
        colorScheme: scheme,
        child: ColoredBox(color: scheme.surface, child: Padding(padding: .all(12), child: content)))
}

@MainActor
@Suite("Material goldens (P8-6)")
struct MaterialGoldenTests {
    @Test(arguments: [false, true]) func buttons(dark: Bool) {
        assertGolden(
            themed(dark, Column(mainAxisSize: .min, children: [
                MaterialButton("Filled", style: .filled, onPressed: {}),
                SizedBox(height: 8),
                MaterialButton("Outlined", style: .outlined, onPressed: {}),
                SizedBox(height: 8),
                MaterialButton("Text", style: .text, onPressed: {}),
                SizedBox(height: 8),
                MaterialButton("Disabled", style: .filled),
            ])),
            dark ? "material_buttons_dark" : "material_buttons_light", height: 200)
    }

    @Test(arguments: [false, true]) func selectionControls(dark: Bool) {
        assertGolden(
            themed(dark, Column(mainAxisSize: .min, children: [
                MaterialSwitch(value: true, label: "Switch on", onChanged: { _ in }),
                MaterialSwitch(value: false, label: "Switch off", onChanged: { _ in }),
                MaterialCheckbox(checked: true, label: "Checked", onChanged: { _ in }),
                MaterialCheckbox(checked: false, label: "Unchecked", onChanged: { _ in }),
                MaterialRadio(selected: true, label: "Selected", onSelected: {}),
                MaterialRadio(selected: false, label: "Not selected", onSelected: {}),
            ])),
            dark ? "material_selection_dark" : "material_selection_light", height: 260)
    }

    @Test func slider() {
        assertGolden(
            themed(false, Column(mainAxisSize: .min, children: [
                MaterialSlider(value: 0, width: 200, label: "Low", onChanged: { _ in }),
                MaterialSlider(value: 0.5, width: 200, label: "Half", onChanged: { _ in }),
                MaterialSlider(value: 1, width: 200, label: "Full", onChanged: { _ in }),
            ])),
            "material_slider", height: 150)
    }

    @Test func tabs() {
        assertGolden(
            themed(false, MaterialTabs(labels: ["One", "Two", "Three"], selected: 1, bodies: [
                Text("Body one"), Text("Body two"), Text("Body three"),
            ])),
            "material_tabs", height: 120)
    }

    @Test func surfaces() {
        assertGolden(
            themed(false, Column(mainAxisSize: .min, children: [
                MaterialCard {
                    Text("Card content")
                },
                SizedBox(height: 8),
                MaterialDivider(),
                MaterialListTile("Title", subtitle: "Subtitle", onTap: {}),
                MaterialListTile("Static tile"),
            ])),
            "material_surfaces", height: 240)
    }

    @Test func scaffoldWithAppBar() {
        assertGolden(
            MaterialScaffold(appBar: MaterialAppBar("Title", leading: Text("<"), actions: [Text("+")])) {
                Padding(padding: .all(16), child: Text("Body"))
            },
            "material_scaffold", height: 160)
    }

    @Test func dropdownOpenInline() throws {
        let tester = WidgetTester(
            themed(false, MaterialDropdown(options: ["Red", "Blue"], selected: 1, placeholder: "Colour")),
            width: 260, height: 170)
        let shown = try #require(tester.find(text: "Blue").first)
        #expect(tester.tap(shown))
        let frame = try #require(tester.pump())
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Goldens").path
        let result = try Golden.check(frame, name: "material_dropdown_open", directory: directory)
        #expect(result == .matched || result == .updated, "\(result)")
    }

    @Test func tooltipBelowItsTarget() throws {
        let controller = OverlayController()
        let tester = WidgetTester(
            Overlay(controller: controller, child: themed(false, Column(children: [
                MaterialTooltip(message: "A tooltip", waitDuration: .zero, overlay: controller, child: Text("Hover target")),
            ]))),
            width: 260, height: 100)
        _ = tester.runtime.handlePointerEvent(PointerEvent(phase: .hover, position: Offset(dx: 20, dy: 20)))
        let frame = try #require(tester.pump())
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Goldens").path
        let result = try Golden.check(frame, name: "material_tooltip", directory: directory)
        #expect(result == .matched || result == .updated, "\(result)")
    }

    @Test(arguments: [false, true]) func dialog(dark: Bool) {
        let controller = OverlayController()
        let scheme: ColorScheme = dark ? .dark : .light
        let tester = WidgetTester(
            MaterialTheme(colorScheme: scheme, child: Overlay(controller: controller, child: ColoredBox(color: scheme.surface))),
            width: 360, height: 260)
        controller.showMaterialDialog(
            title: "Delete file?", message: "This cannot be undone.",
            actions: [MaterialDialogAction("Cancel"), MaterialDialogAction("Delete")])
        guard let frame = tester.pump() else { return }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Goldens").path
        let name = dark ? "material_dialog_dark" : "material_dialog_light"
        let result = try? Golden.check(frame, name: name, directory: directory)
        #expect(result == .matched || result == .updated, "\(String(describing: result))")
    }

    @Test func contextMenu() {
        let controller = OverlayController()
        let tester = WidgetTester(
            Overlay(controller: controller, child: ColoredBox(color: ColorScheme.light.surface)), width: 260, height: 200)
        controller.showMaterialContextMenu(at: Offset(dx: 20, dy: 20), items: [
            MaterialMenuItem("Copy"), MaterialMenuItem("Paste"),
        ])
        guard let frame = tester.pump() else { return }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Goldens").path
        let result = try? Golden.check(frame, name: "material_context_menu", directory: directory)
        #expect(result == .matched || result == .updated, "\(String(describing: result))")
    }
}
