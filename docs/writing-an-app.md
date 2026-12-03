# Writing an app with Adiga

This guide shows how to build a macOS app with Adiga, from the entry point to tests. It follows the Todo app in `Sources/AdigaTodo` and `Examples/TodoDemo`, which is the M2 exit app. For every widget and modifier, see `docs/widgets.md`.

Adiga is pre-release. Apps run on macOS only. Windows (E16) is partly built, and Linux (E17) is not started. Material and Cupertino widget packages exist (E20), with their limits listed in section 13.

## 1. What you need

- macOS with a Swift 6.4.x toolchain (see the comment at the top of `Package.swift`).
- The Adiga package, built and tested in this repository. Run `swift build` first.

## 2. Start from the Todo example

The smallest complete app is the entry point in `Examples/TodoDemo/main.swift`:

```swift
#if os(macOS)
import Adiga
import AdigaTodo

let host = MacHost(
    config: WindowConfig(title: "Adiga Todo", width: 360, height: 480),
    presentation: .metal
)

let model = TodoModel(titles: ["Check the M2 exit criteria", "Try the text field", "Open a todo"])
let runtime = runApp(
    TodoApp(model: model),
    host: host, surface: host.surface, backend: SkiaBackend())
runtime.inspectorShortcutEnabled = true
withExtendedLifetime(runtime) {
    host.run()
}
#endif
```

Each part has a role:

- `MacHost` opens the window. `WindowConfig` sets the title and size in logical points.
- `presentation: .metal` draws with the GPU. `.cpu` is the fallback.
- `runApp(_:host:surface:backend:)` starts the widget tree and returns an `AppRuntime`. Keep a reference to it while the app runs, which is what `withExtendedLifetime` does.
- `SkiaBackend()` draws the frames.
- `host.run()` starts the macOS event loop.
- `inspectorShortcutEnabled = true` makes Command-Shift-I print the element and render trees. Use it while debugging.

Run it with `swift run TodoDemo`.

## 3. Use Adiga from your own package

Your app can live in its own package, which depends on Adiga's products. Use a local path while Adiga is pre-release:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MyApp",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../AdigaUI"),
    ],
    targets: [
        .executableTarget(
            name: "MyApp",
            dependencies: [
                .product(name: "Adiga", package: "AdigaUI"),
            ]
        ),
    ]
)
```

`import Adiga` gives you every public framework module (see `Sources/Adiga/Adiga.swift`), so one import covers widgets, colours, text styles, the macOS host and the Skia backend. Test helpers such as `AdigaTesting` are not in the umbrella, so import them separately in test targets.

This setup is not tested as an external dependency. The examples build inside the Adiga package. If the Skia binary does not resolve from another package, copy the example target into the Adiga package instead.

## 4. Widgets and the tree

A widget is a value that describes part of the UI. The easiest kind is a `ComponentWidget` that builds other widgets:

```swift
struct Greeting: ComponentWidget {
    let name: String

    func build(context: any BuildContext) -> any Widget {
        Padding(padding: .all(16), child: Text("Hello, \(name)"))
    }
}
```

Build the layout from layout widgets such as `Column`, `Row`, `Stack` and `Expanded`. The multi-child widgets take a trailing block:

```swift
Column {
    Text("Todos", style: TextStyle(fontSize: 24, weight: .bold, color: .black))
    SizedBox(height: 12)
    Text("Tap a todo to open it")
}
```

Single-child widgets take a `child:` argument. Modifiers wrap a widget and chain outside-in, as in SwiftUI:

```swift
Text("Save")
    .padding(.all(16))
    .background(Color(value: 0xFF1E_88E5))
    .onTap { save() }
```

The modifier list is in `docs/widgets.md`. Parent-data modifiers (`expanded`, `flexible`, `positioned`) only work directly inside `Row`, `Column`, `Flex` or `Stack`.

## 5. State

Adiga has two ways to hold state.

**Local state with `@State`.** Declare the value on a component widget. Writing it rebuilds the widget:

```swift
struct Counter: ComponentWidget {
    @State var count = 0

    func build(context: any BuildContext) -> any Widget {
        GestureDetector(onTap: { count += 1 }, child: Text("Taps: \(count)"))
    }
}
```

**Shared state with a model.** Put data that several screens use in a `ChangeNotifier` class and call `notifyListeners()` after each change. `TodoModel` does this:

```swift
@MainActor
public final class TodoModel: ChangeNotifier {
    public private(set) var items: [Item] = []

    public func add(_ title: String) -> Int? {
        // ... append the item ...
        notifyListeners()
        return id
    }
}
```

Read the model in a `ListenableBuilder`, which rebuilds when the model changes:

```swift
ListenableBuilder(listenable: model) { _ in
    Text("\(model.items.count) todos")
}
```

`ObservationBuilder` does the same job for `@Observed` models.

Inherited values such as `Theme` (accent colour) and `MediaQuery` (window size and dark mode) reach every widget below them.

## 6. Text input

Use a `TextField` with a `TextEditingController` for its text and a `FocusNode` for keyboard focus. Keep both in the app's state, not in the field:

```swift
let input = TextEditingController()
let inputFocus = FocusNode()

TextField(controller: input, focusNode: inputFocus, style: TextStyle(fontSize: 16))
```

Read the text with `input.text` and clear it with `input.text = ""`. Typing, Backspace, Delete, arrows, Home and End, and Cmd-A, Cmd-C, Cmd-X and Cmd-V work without extra code.

## 7. Buttons and gestures

Make a control with `GestureDetector` and describe it to VoiceOver with `Semantics` or `accessibilityLabel`:

```swift
Text("Add")
    .padding(.all(8))
    .background(Color(value: 0xFF1E_88E5))
    .onTap { add() }
    .semantics(label: "Add todo", role: .button, onTap: { add() })
```

Pointer taps go through the gesture; the `onTap` on `semantics` is what a screen reader triggers. Keep both pointing at the same action.

## 8. Lists

Use `ListView.builder` for long lists. Give every row the same height as `itemExtent`, so the framework can find the rows on screen without building them all:

```swift
ListView.builder(controller: scroll, itemExtent: 44, itemCount: items.count) { index in
    TodoRow(item: items[index], model: model)
}
```

Keep a `ScrollController` in the app's state so the scroll position survives rebuilds. Pass a `KeepAliveCache` as `keepAlive:` to keep the state of rows that scrolled off screen.

## 9. Navigation

A `NavigationController` holds a stack of routes. The first route is the home screen. `Navigator` shows the top route:

```swift
let navigation = NavigationController { _ in TodoListPage(model: model) }

Navigator(controller: navigation)
```

Open a screen from a widget with `context.navigator`, which is the nearest navigation controller, or `nil`:

```swift
let navigator = context.navigator
// ...
navigator?.push { _ in TodoDetailPage(model: model, id: id) }
// ...
_ = navigator?.pop()
```

`pop()` returns `false` at the home screen.

## 10. Accessibility

On macOS, VoiceOver reads the semantics tree. Give interactive widgets a label and role:

```swift
Text("Delete")
    .accessibilityLabel("Delete todo")
    .semantics(role: .button, onTap: delete)
```

Use `accessibilityHint(_:)` for a hint, and `accessibilityHidden()` to leave decorative content out. Check the result with VoiceOver on the built app. Automated tests check the tree only (see section 12).

## 11. Running and iterating

- `swift run MyApp` builds and starts the app.
- `swift run adiga watch <product>` rebuilds and restarts the app each time a Swift file under `Sources/` or `Examples/` changes. The restart keeps your `@State`: each `Codable` `@State` value is saved to `.build/adiga-state/<product>.json` as it changes, and a component at the same place in the tree with the same type gets its value back. A new `watch` session starts clean. `@State` of other types, `@Observable` models, focus and scroll positions are not kept, and a value whose type changed is dropped. `adiga run` always starts fresh.
- `swift run adiga run <product>` builds and starts once.

Run the tests with `swift test`.

## 12. Testing

Test models as plain Swift. `TodoModelTests` create a `TodoModel` and check its items, without a window:

```swift
@Test func toggleFlipsDoneAndDeleteRemoves() throws {
    let model = TodoModel(titles: ["a", "b"])
    let id = try #require(model.items.first?.id)
    model.toggle(id)
    #expect(model.item(id)?.done == true)
}
```

Test the screen with a headless host. `TodoTests` runs the list screen through the software backend and compares it with a golden image in `Tests/AdigaTodoTests/Goldens/`. Update a golden after an intended visual change with `ADIGA_UPDATE_GOLDENS=1`, then review the new image.

To test a screen's behaviour rather than its pixels, use `WidgetTester` from `AdigaTesting`. It runs the widget tree with no window, finds widgets, and taps them:

```swift
@MainActor final class Taps { var count = 0 }

@Test @MainActor func tappingAButtonRunsItsHandler() throws {
    let taps = Taps()
    let tester = WidgetTester(Text("Save").onTap { taps.count += 1 })
    let save = try #require(tester.find(text: "Save").first)
    #expect(tester.tap(save))
    #expect(taps.count == 1)
}
```

- `find(_:)` returns the elements of a widget type, `find(text:)` the `Text` elements with that text, and `find(key:)` the elements with a key (set with `.id(_:)`).
- `tap(_:)` presses and releases at the centre of the element's first box, then pumps one frame. It returns false if the element has no box on screen.
- `pump()` runs a frame if one is scheduled. `pumpWidget(_:)` replaces the whole tree.

Tests that use `WidgetTester` need `AdigaTesting` and `AdigaFramework` in their target's dependencies.

Use `@MainActor` on suites that create widgets, as the existing tests do.

## 13. Limits to plan around

- **macOS only** for running apps. Windows and Linux are not ready.
- **No animations.** There is no animation API, so state changes are immediate.
- **No safe area.** Layout uses the whole window.
- **Text** supports a line limit and alignment (`lineLimit`, `multilineTextAlignment`). On Linux, text is measured and drawn through SkParagraph (FontConfig fonts), and its tests pass; on-screen text is not yet checked on Linux or Windows.
- **Material and Cupertino** widgets are in `AdigaMaterial` and `AdigaCupertino`. The dropdown and tooltip push content down rather than floating over it, and the slider supports drag but not tap. Switches, checkboxes, radios and sliders use the button role, because the framework has no toggled or slider roles yet.
- **Scroll wheel on a Logitech mouse** is not calibrated; the scroll scale is an assumption (10 points per line).
- **Hot reload** restarts the app. It keeps `Codable` `@State` (see `adiga watch` above) but not other state.
- **Shadows and circle clips** are not yet checked on screen.

## 14. A structure to copy

A small app usually has this shape:

```
MyApp/
  Sources/
    MyAppModel/        plain models: ChangeNotifier classes, value types, no UI
    MyApp/             widgets: the app widget, one widget per screen, shared styles
  Examples/
    MyAppDemo/main.swift   the entry point, as in section 2
  Tests/
    MyAppModelTests/   tests for the models
    MyAppTests/        golden tests for the screens
```

Keep the models free of widgets, so you can test them without a window. Keep each screen in its own widget, and pass the model and controllers into it, as `TodoApp` does.
