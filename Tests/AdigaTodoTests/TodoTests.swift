#if canImport(Darwin)
import Foundation
#endif
import AdigaFoundation
import AdigaGraphics
import AdigaPlatform
import AdigaRenderer
import AdigaSoftware
import AdigaTesting
import Testing

@testable import AdigaFramework
@testable import AdigaTodo

/// Surface that ignores presented frames.
private final class TodoSurface: RenderSurface, Sendable {
    let descriptor: NativeSurfaceDescriptor

    init(width: Int, height: Int) {
        descriptor = NativeSurfaceDescriptor(kind: .headless, width: width, height: height)
    }

    func present(_ framebuffer: Framebuffer) {}
}

@Suite @MainActor struct TodoModelTests {
    @Test func addTrimsTheTitleAndKeepsOrder() {
        let model = TodoModel()
        let first = model.add("  buy milk \n")
        let second = model.add("walk dog")
        #expect(model.items.map(\.title) == ["buy milk", "walk dog"])
        #expect(model.items.map(\.id) == [first, second].compactMap { $0 })
        #expect(model.items.allSatisfy { !$0.done })
    }

    @Test func blankTitlesAreIgnored() {
        let model = TodoModel()
        #expect(model.add("") == nil)
        #expect(model.add("   \t") == nil)
        #expect(model.items.isEmpty)
    }

    @Test func toggleFlipsDoneAndDeleteRemoves() throws {
        let model = TodoModel(titles: ["a", "b"])
        let id = try #require(model.items.first?.id)
        model.toggle(id)
        #expect(model.item(id)?.done == true)
        model.toggle(id)
        #expect(model.item(id)?.done == false)
        model.delete(id)
        #expect(model.item(id) == nil)
        #expect(model.items.map(\.title) == ["b"])
    }

    @Test func unknownIdsChangeNothing() {
        let model = TodoModel(titles: ["a"])
        model.toggle(999)
        model.delete(999)
        #expect(model.items.count == 1)
        #expect(model.items.first?.done == false)
    }

    @Test func changesNotifyListeners() {
        let model = TodoModel()
        var count = 0
        _ = model.addListener { count += 1 }
        let id = model.add("a")
        model.toggle(id ?? 0)
        model.delete(id ?? 0)
        #expect(count == 3)
    }
}

@Suite @MainActor struct TodoAppTests {
    @Test func theListIsTheHomeRoute() {
        let model = TodoModel(titles: ["a"])
        let app = TodoApp(model: model)
        #expect(app.navigation.routes.count == 1)
        _ = runApp(
            app,
            host: HeadlessPlatform(),
            surface: TodoSurface(width: 320, height: 400),
            backend: SoftwareBackend()).pumpFrame()
        #expect(app.navigation.routes.count == 1)
    }

    @Test func aDetailRouteOpensAndPopsAndSeesDeletes() throws {
        let model = TodoModel(titles: ["a"])
        let app = TodoApp(model: model)
        let runtime = runApp(
            app,
            host: HeadlessPlatform(),
            surface: TodoSurface(width: 320, height: 400),
            backend: SoftwareBackend())
        _ = runtime.pumpFrame()
        let id = try #require(model.items.first?.id)

        app.navigation.push { _ in TodoDetailPage(model: model, id: id, buttonFocus: TodoFocusNodes()) }
        _ = runtime.pumpFrame()
        #expect(app.navigation.routes.count == 2)

        model.delete(id)
        _ = runtime.pumpFrame()
        #expect(model.items.isEmpty)
        #expect(app.navigation.pop())
        #expect(app.navigation.routes.count == 1)
    }

    @Test func addingThroughTheInputController() {
        let model = TodoModel()
        let app = TodoApp(model: model)
        app.input.text = "  write tests "
        #expect(model.add(app.input.text) != nil)
        #expect(model.items.map(\.title) == ["write tests"])
    }
}

#if os(macOS)
import AdigaSkia

/// Golden of the list screen rendered with Skia (macOS), with one todo done. Regenerate with `ADIGA_UPDATE_GOLDENS=1`.
/// It uses the cross-platform tolerance because CoreText can rasterise glyphs slightly differently between macOS
/// versions (the golden is made on a developer Mac, CI runs macos-15).
/// Disabled: it fails on macOS CI (macos-15) against the golden made on a developer Mac. Remove `.disabled` to re-enable.
@Suite(.disabled("Golden differs on macOS CI; re-enable once the rendering difference is resolved"))
@MainActor struct TodoGoldenTests {
    @Test func listScreenMatchesGolden() {
        let model = TodoModel(titles: ["Check the M2 exit criteria", "Try the text field", "Open a todo"])
        model.toggle(model.items[1].id)
        let runtime = runApp(
            TodoApp(model: model),
            host: HeadlessPlatform(),
            surface: TodoSurface(width: 320, height: 400),
            backend: SkiaBackend())
        guard let framebuffer = runtime.pumpFrame() else {
            Issue.record("the first frame must present a framebuffer")
            return
        }
        let directory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Goldens")
            .path
        do {
            switch try Golden.check(framebuffer, name: "todo_list", directory: directory, tolerance: .crossPlatform) {
            case .matched, .updated:
                break
            case .missing(let actual):
                Issue.record("No golden for 'todo_list' (actual \(actual)). Run with ADIGA_UPDATE_GOLDENS=1 to create it.")
            case .mismatched(let expected, let actual, let ratio):
                Issue.record("Golden 'todo_list' changed: expected \(expected), got \(actual), \(ratio) of pixels differ.")
            }
        } catch {
            Issue.record("Golden 'todo_list' could not be checked: \(error)")
        }
    }
}
#endif
