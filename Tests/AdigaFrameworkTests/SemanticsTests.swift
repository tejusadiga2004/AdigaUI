import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework

/// Surface that ignores presented frames.
private final class SemanticsSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

/// Counts calls made by a test closure.
@MainActor
private final class TapCount {
    var value = 0
}

/// Holds a label that a test changes between frames.
@MainActor
private final class LabelModel: ChangeNotifier {
    var label = "First"

    func set(_ value: String) {
        label = value
        notifyListeners()
    }
}

@Suite @MainActor struct SemanticsTests {
    @Test func aSemanticBoxBecomesANodeAtItsRenderedRect() {
        let taps = TapCount()
        let app = Column(children: [
            Semantics(
                label: "Add", role: .button, onTap: { taps.value += 1 },
                child: SizedBox(width: 100, height: 40, child: ColoredBox(color: Color(value: 0xFF00_FF00)))),
            Semantics(
                label: "Hello", role: .text,
                child: SizedBox(width: 100, height: 20, child: ColoredBox(color: Color(value: 0xFF00_0000)))),
        ])
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: SemanticsSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()

        let children = runtime.semanticsTree?.children ?? []
        #expect(children.count == 2)
        #expect(children.first?.label == "Add")
        #expect(children.first?.role == SemanticsRole.button)
        #expect(children.first?.rect == Rect.fromLTWH(0, 0, 100, 40))
        #expect(children.last?.label == "Hello")
        #expect(children.last?.role == SemanticsRole.text)
        #expect(children.last?.rect == Rect.fromLTWH(0, 40, 100, 20))
        #expect(children.first?.isTappable == true)
        #expect(children.last?.isTappable == false)
        runtime.stop()
    }

    @Test func pressingANodeRunsItsTap() {
        let taps = TapCount()
        let app = Semantics(label: "Add", role: .button, onTap: { taps.value += 1 }, child: SizedBox(width: 50, height: 50))
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: SemanticsSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        runtime.semanticsTree?.children.first?.performTap?()
        #expect(taps.value == 1)
        runtime.stop()
    }

    @Test func nestedSemanticBoxesNestTheirNodes() {
        let app = Semantics(
            label: "Outer", role: .none,
            child: Semantics(label: "Inner", role: .text, child: SizedBox(width: 30, height: 30)))
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: SemanticsSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        let outer = runtime.semanticsTree?.children.first
        #expect(outer?.label == "Outer")
        #expect(outer?.children.first?.label == "Inner")
        runtime.stop()
    }

    @Test func aChangedLabelReachesTheTreeOnTheNextFrame() {
        let model = LabelModel()
        let app = ListenableBuilder(listenable: model) { _ in
            Semantics(label: model.label, role: .text, child: SizedBox(width: 30, height: 30))
        }
        let runtime = runApp(
            app, host: HeadlessPlatform(), surface: SemanticsSurface(width: 200, height: 100), backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        #expect(runtime.semanticsTree?.children.first?.label == "First")

        model.set("Second")
        _ = runtime.pumpFrame()
        #expect(runtime.semanticsTree?.children.first?.label == "Second")
        runtime.stop()
    }
}
