import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

@MainActor
private final class Probe {
    var events: [String] = []
    var bump: (@MainActor () -> Void)?
    var hide: (@MainActor () -> Void)?
}

@MainActor
private struct Counter: ComponentWidget {
    var key: Key? = nil
    let probe: Probe
    @State var n = 0

    func build(context: any BuildContext) -> any Widget {
        probe.bump = { [self] in n += 1 }
        return Text("n").onChange(of: n) { old, new in probe.events.append("\(old)->\(new)") }
    }
}

@MainActor
private struct Toggler: ComponentWidget {
    var key: Key? = nil
    let probe: Probe
    @State var shown = true

    func build(context: any BuildContext) -> any Widget {
        probe.hide = { [self] in shown = false }
        if shown {
            return SizedBox(width: 10, height: 10)
                .onAppear { probe.events.append("appear") }
                .onDisappear { probe.events.append("disappear") }
        }
        return SizedBox()
    }
}

@Suite("SwiftUI modifiers with no platform support")
@MainActor
struct SwiftUIModifierTests {
    private func start(_ widget: any Widget, width: Int = 200, height: Int = 100) -> AppRuntime {
        let runtime = runApp(
            widget, host: HeadlessPlatform(), surface: HeadlessSurface(width: width, height: height),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        return runtime
    }

    private func frame(of key: Key, in runtime: AppRuntime) -> Rect? {
        var found: Element?
        func visit(_ element: Element) {
            if element.widget.key == key, found == nil { found = element }
            element.visitChildren(visit)
        }
        if let root = runtime.rootElement { visit(root) }
        return found?.globalFrame
    }

    private func settle() async {
        for _ in 0..<5 { await Task.yield() }
    }

    // MARK: Lifecycle

    @Test func onAppearRunsOnceAndOnDisappearRunsWhenTheWidgetLeaves() async {
        let probe = Probe()
        let runtime = start(Toggler(probe: probe))
        await settle()
        #expect(probe.events == ["appear"])
        probe.hide?()
        _ = runtime.pumpFrame()
        #expect(probe.events == ["appear", "disappear"])
        runtime.stop()
    }

    @Test func onChangeReportsOldAndNewValuesButNotTheFirstBuild() async {
        let probe = Probe()
        let runtime = start(Counter(probe: probe))
        await settle()
        #expect(probe.events.isEmpty)
        probe.bump?()
        _ = runtime.pumpFrame()
        await settle()
        probe.bump?()
        _ = runtime.pumpFrame()
        await settle()
        #expect(probe.events == ["0->1", "1->2"])
        runtime.stop()
    }

    @Test func taskStartsOnMountAndIsCancelledWhenTheWidgetLeaves() async {
        let probe = Probe()
        let runtime = start(TaskHost(probe: probe))
        await settle()
        #expect(probe.events == ["started"])
        probe.hide?()
        _ = runtime.pumpFrame()
        await settle()
        #expect(probe.events == ["started", "cancelled"])
        runtime.stop()
    }

    // MARK: Layout

    @Test func fixedSizeLetsTheChildKeepItsIdealSizeInsideASmallerParent() throws {
        let key = Key.value("inner")
        let app = Align(
            alignment: .topLeft,
            child: SizedBox(
                width: 20, height: 20,
                child: Align(
                    alignment: .topLeft,
                    child: SizedBox(key: key, width: 50, height: 30).fixedSize())))
        let runtime = start(app)
        let frame = try #require(frame(of: key, in: runtime))
        #expect(frame.width == 50 && frame.height == 30, "actual \(frame)")
        runtime.stop()
    }

    @Test func fixedSizeOnOneAxisLeavesTheOtherAxisBounded() throws {
        let key = Key.value("inner")
        let app = Align(
            alignment: .topLeft,
            child: SizedBox(
                width: 20, height: 20,
                child: Align(
                    alignment: .topLeft,
                    child: SizedBox(key: key, width: 50, height: 30).fixedSize(horizontal: true, vertical: false))))
        let runtime = start(app)
        let frame = try #require(frame(of: key, in: runtime))
        #expect(frame.width == 50)
        #expect(frame.height == 20, "the height stays limited by the 20-point parent, actual \(frame)")
        runtime.stop()
    }

    @Test func positionCentresTheChildAtThePoint() throws {
        let key = Key.value("dot")
        let runtime = start(SizedBox(key: key, width: 20, height: 10).position(x: 100, y: 50))
        let frame = try #require(frame(of: key, in: runtime))
        #expect(frame == Rect.fromLTWH(90, 45, 20, 10), "actual \(frame)")
        runtime.stop()
    }

    @Test func containerRelativeFrameTakesAShareOfTheOfferedWidth() throws {
        let key = Key.value("col")
        let app = Align(
            alignment: .topLeft,
            child: SizedBox(key: key, height: 10).containerRelativeFrame(.horizontal, count: 3, span: 2, spacing: 10))
        let runtime = start(app)
        // A layout builder builds its child on the frame after the first layout.
        _ = runtime.pumpFrame()
        _ = runtime.pumpFrame()
        // 200 wide, 3 columns, 10 spacing: column = 60; span 2 = 60 * 2 + 10 = 130.
        var widths: [Double] = []
        var names: [String] = []
        func visit(_ element: Element) {
            if let frame = element.globalFrame { widths.append(frame.width) }
            names.append("\(type(of: element.widget))")
            element.visitChildren(visit)
        }
        if let root = runtime.rootElement { visit(root) }
        #expect(widths.contains(130), "actual \(widths) \(names)")
        runtime.stop()
    }

    // MARK: Colour filters

    @Test func theColourMatricesBehaveAtTheirIdentityAndExtremes() {
        let colour = Color(alpha: 255, red: 200, green: 100, blue: 50)
        #expect(ColorFilter.saturation(1).apply(to: colour) == colour)
        #expect(ColorFilter.contrast(1).apply(to: colour) == colour)
        #expect(ColorFilter.brightness(0).apply(to: colour) == colour)
        #expect(ColorFilter.hueRotation(0).apply(to: colour) == colour)
        let grey = ColorFilter.saturation(0).apply(to: colour)
        #expect(grey.red == grey.green && grey.green == grey.blue)
        #expect(ColorFilter.brightness(1).apply(to: colour) == Color(alpha: 255, red: 255, green: 255, blue: 255))
        #expect(ColorFilter.brightness(-1).apply(to: colour) == Color(alpha: 255, red: 0, green: 0, blue: 0))
        #expect(ColorFilter.matrix([1]).apply(to: colour) == colour, "a malformed matrix is ignored")
    }

    @Test func aMatrixFilterSurvivesThePictureCodec() throws {
        var canvas = Canvas()
        canvas.saveLayer(LayerEffects(colorFilter: .brightness(0.25)))
        canvas.drawRect(Rect.fromLTWH(0, 0, 4, 4), Paint(color: .black))
        canvas.restore()
        let picture = canvas.finish()
        let decoded = try PictureCodec.decode(PictureCodec.encode(picture))
        #expect(decoded == picture)
    }

    @Test func brightnessLightensWhatTheWidgetPaints() throws {
        let runtime = start(
            Align(alignment: .topLeft, child: SizedBox(width: 40, height: 40, child: ColoredBox(color: .black)))
                .brightness(0.5))
        let frame = try #require(runtime.pumpFrame() ?? nil)
        let pixel = frame.color(x: 10, y: 10)
        #expect(pixel.red > 100 && pixel.red == pixel.green, "black lifted toward grey, actual \(pixel)")
        runtime.stop()
    }

    @Test func colourModifiersWrapTheChildInAFilter() {
        #expect((SizedBox() as any Widget).saturation(0) is Filtered)
        #expect((SizedBox() as any Widget).blur(radius: 4) is Filtered)
        let blurred = (SizedBox() as any Widget).blur(radius: 4) as? Filtered
        #expect(blurred?.imageFilter == .blur(sigmaX: 4, sigmaY: 4))
        let none = (SizedBox() as any Widget).blur(radius: 0) as? Filtered
        #expect(none?.imageFilter == nil)
    }
}

@MainActor
private struct TaskHost: ComponentWidget {
    var key: Key? = nil
    let probe: Probe
    @State var shown = true

    func build(context: any BuildContext) -> any Widget {
        probe.hide = { [self] in shown = false }
        guard shown else { return SizedBox() }
        return SizedBox(width: 5, height: 5).task { [probe] in
            probe.events.append("started")
            do {
                try await Task.sleep(for: .seconds(30))
            } catch {
                probe.events.append("cancelled")
            }
        }
    }
}
