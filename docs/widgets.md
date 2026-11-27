# Adiga widget reference

Every public widget in `AdigaFramework`, grouped by purpose. Each entry lists the constructor parameters as they appear in the source, and a short example. Parameters with a default can be left out. `key` is optional on every widget and is only needed to keep a widget's state when its position in the tree changes.

Widgets fall into three kinds:

- **Component widgets** (`ComponentWidget`) build other widgets from `build(context:)`. You write these yourself by conforming to `ComponentWidget`.
- **Render-object widgets** create a layout or paint object directly. They are the building blocks of the layout widgets below. Their names match the layout behaviour they give.
- **Inherited widgets** (`InheritedWidget`) share data with their descendants, such as `Theme` and `MediaQuery`.

Render objects (`RenderBox`, `RenderProxyBox` and the others) are internal. Use the widgets instead.

Callbacks are `@MainActor` closures. Colors use `Color`, lengths are `Double` in logical points, and insets use `EdgeInsets`.

---

## Text and editing

### `Text`

A run of text, drawn with the current style.

```swift
Text(_ text: String, key: Key? = nil, style: TextStyle? = nil)
```

- `text`: the string to show.
- `style`: font size, weight and colour. Without it, the nearest `DefaultTextStyle` applies.

```swift
Text("Todos", style: TextStyle(fontSize: 24, weight: .bold, color: .black))
```

### `DefaultTextStyle`

Sets the text style for every `Text` below it that has no style of its own.

```swift
DefaultTextStyle(key: Key? = nil, style: TextStyle, child: (any Widget)? = nil)
```

### `TextField`

An editable single-line field. It keeps its text in a `TextEditingController` and its keyboard focus in a `FocusNode`. Typing, Backspace, Delete, arrows, Home and End, and Cmd-A, Cmd-C, Cmd-X and Cmd-V work through the keyboard.

```swift
TextField(
    key: Key? = nil,
    controller: TextEditingController,
    focusNode: FocusNode,
    style: TextStyle? = nil,
    clipboard: (any Clipboard)? = nil)
```

- `controller`: holds the text. Read `controller.text` to get the value, and set it to change the field. Set it to `""` to clear.
- `focusNode`: holds keyboard focus. Create one per field.
- `clipboard`: defaults to the platform clipboard.

```swift
let input = TextEditingController()
let focus = FocusNode()
TextField(controller: input, focusNode: focus, style: TextStyle(fontSize: 16))
```

### `Image`

Draws a raster image.

```swift
Image(key: Key? = nil, image: RasterImage, fit: BoxFit = .contain)
```

- `fit`: how the image fills its box (`.contain`, and the other `BoxFit` values).

---

## Layout: boxes and alignment

### `Padding`

Adds space around a child.

```swift
Padding(key: Key? = nil, padding: EdgeInsets, child: (any Widget)? = nil)
```

```swift
Padding(padding: .all(16), child: Text("Hello"))
```

`EdgeInsets` has `.all(_:)` and `.symmetric(horizontal:vertical:)`.

### `SizedBox`

A fixed-size box, or a spacer when it has no child.

```swift
SizedBox(key: Key? = nil, width: Double? = nil, height: Double? = nil, child: (any Widget)? = nil)
```

```swift
SizedBox(height: 12)                       // vertical gap
SizedBox(width: 64, height: 36, child: button)
```

### `ConstrainedBox`

Limits the child's size to the given `BoxConstraints`.

```swift
ConstrainedBox(key: Key? = nil, constraints: BoxConstraints, child: (any Widget)? = nil)
```

### `Container`

A convenience box with optional padding, colour, width and height around a child.

```swift
Container(
    key: Key? = nil,
    padding: EdgeInsets? = nil,
    color: Color? = nil,
    width: Double? = nil,
    height: Double? = nil,
    child: (any Widget)? = nil)
```

### `ColoredBox`

Fills its box with a colour.

```swift
ColoredBox(key: Key? = nil, color: Color, child: (any Widget)? = nil)
```

### `Align`

Places the child at an alignment inside the available space.

```swift
Align(
    key: Key? = nil,
    alignment: Alignment = .center,
    widthFactor: Double? = nil,
    heightFactor: Double? = nil,
    child: (any Widget)? = nil)
```

### `Center`

Shorthand for `Align` with centred alignment.

```swift
Center(key: Key? = nil, widthFactor: Double? = nil, heightFactor: Double? = nil, child: (any Widget)? = nil)
```

### `AspectRatio`

Sizes the child to a width-to-height ratio.

```swift
AspectRatio(key: Key? = nil, aspectRatio: Double, child: (any Widget)? = nil)
```

### `FittedBox`

Scales the child to fit its box.

```swift
FittedBox(key: Key? = nil, fit: BoxFit = .contain, child: (any Widget)? = nil)
```

### `LayoutBuilder`

Builds its child from the constraints it receives, so a layout can change with the available space.

```swift
LayoutBuilder(key: Key? = nil, builder: @escaping @MainActor (any BuildContext, BoxConstraints) -> any Widget)
```

```swift
LayoutBuilder { context, constraints in
    constraints.maxWidth > 600 ? wideLayout : narrowLayout
}
```

---

## Layout: rows, columns and stacks

### `Row`, `Column` and `Flex`

Lay children out in a line. `Row` is horizontal, `Column` is vertical, and `Flex` takes the direction explicitly.

```swift
Row(key: Key? = nil, children: [any Widget] = [])
Row(key: Key? = nil) { /* @WidgetBuilder content */ }
Column(key: Key? = nil, children: [any Widget] = [])
Flex(key: Key? = nil, direction: Axis, children: [any Widget] = [])
```

Each form also takes the children as a trailing `@WidgetBuilder` block.

```swift
Column {
    Text("Title")
    SizedBox(height: 12)
    Text("Body")
}
```

### `Expanded`

Makes a child in a `Row` or `Column` take a share of the remaining space. Use it inside a flex layout.

```swift
Expanded(key: Key? = nil, flex: Int = 1, child: any Widget)
```

### `Flexible`

Like `Expanded`, but the child may be smaller than its share.

```swift
Flexible(key: Key? = nil, flex: Int = 1, fit: FlexFit = .loose, child: any Widget)
```

### `Spacer`

An `Expanded` with no child, which pushes its neighbours apart.

```swift
Spacer(key: Key? = nil, flex: Int = 1)
```

### `Stack`

Layers children on top of each other. Use `Positioned` to place a child at fixed offsets.

```swift
Stack(key: Key? = nil, children: [any Widget] = [])
Stack(key: Key? = nil) { /* @WidgetBuilder content */ }
```

### `Positioned`

Places a child in a `Stack` at the given edges or size.

```swift
Positioned(
    key: Key? = nil,
    left: Double? = nil, top: Double? = nil,
    right: Double? = nil, bottom: Double? = nil,
    width: Double? = nil, height: Double? = nil,
    child: (any Widget)? = nil)
```

```swift
Stack {
    Positioned(left: 0, top: 0, width: 100, height: 50, child: panel)
}
```

### `Wrap`

Lays children out in rows that wrap onto a new line when they run out of width.

```swift
Wrap(
    key: Key? = nil,
    direction: Axis = .horizontal,
    spacing: Double = 0,
    runSpacing: Double = 0,
    children: [any Widget] = [])
```

---

## Effects and clipping

These change how a child is drawn without changing its layout.

### `Opacity`

```swift
Opacity(key: Key? = nil, opacity: Double, child: (any Widget)? = nil)
```

### `Transform`

Applies a `Matrix4` to the child when it is drawn. The matrix turns or scales about `pivot`, which defaults to the top-left corner. `.center` turns about the middle.

```swift
Transform(key: Key? = nil, matrix: Matrix4, pivot: Alignment = .topLeft, child: (any Widget)? = nil)
```

### `DecoratedBox`

Draws a background colour and a border, with rounded corners.

```swift
DecoratedBox(
    key: Key? = nil,
    color: Color? = nil,
    cornerRadius: Double = 0,
    borderWidth: Double = 0,
    borderColor: Color = .black,
    shadow: Shadow? = nil,
    child: (any Widget)? = nil)
```

### `ClipRect`, `ClipRRect` and `ClipPath`

Clip the child to a rectangle, a rounded rectangle, or a `Path`.

```swift
ClipRect(key: Key? = nil, child: (any Widget)? = nil)
ClipRRect(key: Key? = nil, radius: Double, child: (any Widget)? = nil)
ClipPath(key: Key? = nil, path: Path, child: (any Widget)? = nil)
```

### `BackdropFilter`

Applies an `ImageFilter` to what is already drawn behind the child, such as a blur.

```swift
BackdropFilter(key: Key? = nil, filter: ImageFilter, child: (any Widget)? = nil)
```

### `CustomPaint`

Draws with your own `CustomPainter` over the child.

```swift
CustomPaint(key: Key? = nil, painter: (any CustomPainter)? = nil, child: (any Widget)? = nil)
```

---

## Gestures, pointers and cursors

### `GestureDetector`

Reports taps, double taps, long presses, vertical drags and pinch magnification on its child. A recogniser is created only for the callbacks you set. When a parent and a child both set a tap callback, the innermost one wins.

```swift
GestureDetector(
    key: Key? = nil,
    onTap: (@MainActor () -> Void)? = nil,
    onDoubleTap: (@MainActor () -> Void)? = nil,
    onLongPress: (@MainActor () -> Void)? = nil,
    onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
    onVerticalDragEnd: (@MainActor () -> Void)? = nil,
    onMagnify: (@MainActor (Double) -> Void)? = nil,
    child: (any Widget)? = nil)
```

```swift
GestureDetector(onTap: { model.toggle(id) }, child: Text("[ ]"))
```

### `Listener`

Reports raw pointer events on its child. Use it for scroll-wheel, hover or pointer-down handling where `GestureDetector` is too high-level.

```swift
Listener(
    key: Key? = nil,
    onPointerDown: (@MainActor () -> Void)? = nil,
    onScroll: (@MainActor (Offset) -> Void)? = nil,
    onTap: (@MainActor () -> Void)? = nil,
    onVerticalDragUpdate: (@MainActor (Double) -> Void)? = nil,
    onVerticalDragEnd: (@MainActor () -> Void)? = nil,
    onLongPress: (@MainActor () -> Void)? = nil,
    onDoubleTap: (@MainActor () -> Void)? = nil,
    onMagnify: (@MainActor (Double) -> Void)? = nil,
    onHoverEnter: (@MainActor () -> Void)? = nil,
    onHoverExit: (@MainActor () -> Void)? = nil,
    hoverCursor: CursorShape? = nil,
    child: (any Widget)? = nil)
```

### `MouseRegion`

Reports when the pointer enters or leaves its child, and can change the cursor while it is over the child.

```swift
MouseRegion(
    key: Key? = nil,
    onEnter: (@MainActor () -> Void)? = nil,
    onExit: (@MainActor () -> Void)? = nil,
    cursor: CursorShape? = nil,
    child: (any Widget)? = nil)
```

### `Scrollbar`

Draws a scrollbar for a `ScrollController`. It has no child.

```swift
Scrollbar(key: Key? = nil, controller: ScrollController)
```

---

## Focus

### `Focus`

Gives a subtree a `FocusNode`, so keyboard input can reach it.

```swift
Focus(key: Key? = nil, node: FocusNode, child: (any Widget)? = nil)
```

### `FocusAttach`

Attaches a `FocusNode` to a child without the component wrapper of `Focus`. Use it when you already have a render-level child to attach to.

```swift
FocusAttach(key: Key? = nil, node: FocusNode, child: (any Widget)? = nil)
```

---

## Scrolling and lists

### `ScrollView`

A scrolling container for slivers.

```swift
ScrollView(
    key: Key? = nil,
    controller: ScrollController,
    showsScrollbar: Bool = true,
    slivers: [any Widget] = [])
```

### `CustomScrollView`

A scrolling container for slivers with no scrollbar option. Use it to combine lists, grids and padding in one scroll.

```swift
CustomScrollView(key: Key? = nil, controller: ScrollController, slivers: [any Widget] = [])
```

### `ListView`

A scrolling list of children. For long lists use `ListView.builder`, which builds only the rows on screen.

```swift
ListView(key: Key? = nil, controller: ScrollController, children: [any Widget] = [])

ListView.builder(
    key: Key? = nil,
    controller: ScrollController,
    itemExtent: Double,
    itemCount: Int,
    keepAlive: KeepAliveCache? = nil,
    itemBuilder: @escaping @MainActor (Int) -> any Widget) -> LazyListView
```

- `itemExtent`: the fixed height of each row. Rows must all be this height.
- `keepAlive`: keeps the state of recently scrolled-away rows. Pass a `KeepAliveCache(capacity:)` to enable it.

```swift
ListView.builder(controller: scroll, itemExtent: 44, itemCount: items.count) { index in
    TodoRow(item: items[index])
}
```

### `GridView`

A scrolling grid with a fixed number of columns.

```swift
GridView(
    key: Key? = nil,
    controller: ScrollController,
    crossAxisCount: Int,
    mainAxisExtent: Double,
    children: [any Widget] = [])
```

### `LazyListView` and `SliverChildBuilderDelegate`

`ListView.builder` is built on these. Use them directly only when you need the delegate or the keep-alive cache themselves.

```swift
LazyListView(
    key: Key? = nil,
    controller: ScrollController,
    itemExtent: Double,
    delegate: any SliverChildDelegate,
    keepAlive: KeepAliveCache? = nil)

SliverChildBuilderDelegate(childCount: Int, builder: @escaping @MainActor (Int) -> any Widget)
```

### `KeepAliveCache`

Holds the state of up to `capacity` rows that have scrolled off screen, so scrolling back does not rebuild them.

```swift
KeepAliveCache(capacity: Int)
```

### `ScrollController`

Holds the scroll position. Pass the same controller to a list and to a `Scrollbar`.

### Slivers

Slivers are the children of `ScrollView` and `CustomScrollView`.

```swift
Viewport(key: Key? = nil, controller: ScrollController? = nil, children: [any Widget] = [])
SliverList(key: Key? = nil, children: [any Widget] = [])
SliverGrid(key: Key? = nil, crossAxisCount: Int, mainAxisExtent: Double, children: [any Widget] = [])
SliverToBoxAdapter(key: Key? = nil, child: (any Widget)? = nil)
SliverPadding(key: Key? = nil, padding: EdgeInsets, child: (any Widget)? = nil)
```

---

## Navigation and overlays

### `Navigator`

Shows the top route of a `NavigationController`. Each `push` adds a route on top, and `pop` removes it.

```swift
Navigator(key: Key? = nil, controller: NavigationController)
```

### `NavigationController`

Holds the stack of routes. The first route is the home route.

```swift
let navigation = NavigationController { _ in HomePage() }
navigation.push { _ in DetailPage() }   // open a route
let closed = navigation.pop()           // returns false at the home route
navigation.canPop                       // true when a route can be popped
```

### `NavigatorScope` and `context.navigator`

Gives descendants access to the navigator. `context.navigator` in a `build` method returns the `NavigationController` for the nearest `Navigator`, or `nil`.

```swift
NavigatorScope(key: Key? = nil, controller: NavigationController, child: (any Widget)? = nil)
```

### `Overlay`

Shows entries above its child. `OverlayController.insert(_:)` adds an `OverlayEntry`, and `OverlayEntry.remove()` removes it.

```swift
Overlay(key: Key? = nil, controller: OverlayController, child: (any Widget)? = nil)

let overlays = OverlayController()
let entry = overlays.insert { _ in Text("Saved") }
entry.remove()
```

---

## State and builders

### `ListenableBuilder`

Rebuilds its child when a `ChangeNotifier` changes. Use it to show a model that is not an observable.

```swift
ListenableBuilder(key: Key? = nil, listenable: ChangeNotifier, builder: @escaping @MainActor (any BuildContext) -> any Widget)
```

```swift
ListenableBuilder(listenable: model) { _ in
    Text("\(model.items.count) todos")
}
```

### `ObservationBuilder`

Rebuilds its child when an `ObservableModel` changes. Use it with `@Observed` models.

```swift
ObservationBuilder(key: Key? = nil, model: any ObservableModel, builder: @escaping @MainActor (any BuildContext) -> any Widget)
```

### `Builder`

Builds a child from the `BuildContext` it is given, so you can read inherited data at that point in the tree.

```swift
Builder(key: Key? = nil, builder: @escaping @MainActor (any BuildContext) -> any Widget)
```

---

## Inherited data

### `Theme`

Provides an accent colour to the widgets below it.

```swift
Theme(key: Key? = nil, accent: Color, child: (any Widget)? = nil)
```

### `MediaQuery`

Provides the window size, device pixel ratio and dark-mode flag. Read it through `MediaQueryData`.

```swift
MediaQuery(key: Key? = nil, data: MediaQueryData, child: (any Widget)? = nil)
MediaQueryData(size: Size, devicePixelRatio: Double, isDarkMode: Bool)
```

---

## Semantics (accessibility)

### `Semantics`

Describes its child to assistive technology such as VoiceOver. Give interactive widgets a `label`, a `role` and an `onTap`, so they are announced and can be activated.

```swift
Semantics(
    key: Key? = nil,
    label: String? = nil,
    role: SemanticsRole = .none,
    onTap: (@MainActor () -> Void)? = nil,
    child: (any Widget)? = nil)
```

`SemanticsRole` is `.none`, `.text` or `.button`.

```swift
Semantics(label: "Add todo", role: .button, onTap: add, child: addButton)
```

---

## Modifiers

Any widget can be wrapped with a modifier. Each modifier returns a new widget with the original as its child, so calls chain outside-in, as in SwiftUI:

```swift
Text("Save")
    .padding(.all(16))
    .background(TodoColors.accent)
    .onTap { save() }
```

Each modifier is one wrapper widget. The wrapper is listed in brackets.

| Modifier | Wrapper | Notes |
| --- | --- | --- |
| `padding(_:)` | `Padding` | `EdgeInsets` |
| `sized(width:height:)` | `SizedBox` | Either side may be `nil` |
| `constrained(_:)` | `ConstrainedBox` | `BoxConstraints` |
| `aspectRatio(_:)` | `AspectRatio` | width / height |
| `fitted(_:)` | `FittedBox` | `BoxFit`, default `.contain` |
| `aligned(_:)` | `Align` | `Alignment`, default `.center` |
| `centered()` | `Center` | |
| `expanded(flex:)` | `Expanded` | Only directly inside `Row`, `Column` or `Flex` |
| `flexible(flex:fit:)` | `Flexible` | Only directly inside `Row`, `Column` or `Flex` |
| `positioned(left:top:right:bottom:width:height:)` | `Positioned` | Only directly inside `Stack` |
| `offset(x:y:)` | `Transform` | Moves the child when drawn; layout is unchanged |
| `rotationEffect(_:)` | `Transform` | Turns about the centre, in radians |
| `scaleEffect(_:)`, `scaleEffect(x:y:)` | `Transform` | Scales about the centre |
| `hidden()` | `IgnorePointer` around `Opacity` | Fully transparent; keeps layout; takes no taps |
| `allowsHitTesting(_:)` | `IgnorePointer` | `false` draws the child but passes pointers through it |
| `disabled(_:)` | `IgnorePointer` | Stops pointer input; does not grey out the child |
| `shadow(color:radius:x:y:)` | `DecoratedBox` | Shadow of the child's rectangle; the blur may be ignored by some backends |
| `clipShape(.circle)` | `ClipOval` | Oval inscribed in the child's box; taps outside it are not hit |
| `accessibilityHint(_:)` | `Semantics` | A hint spoken after the label |
| `accessibilityHidden(_:)` | `Semantics` | Removes the child and its contents from the accessibility tree |
| `background(_:)` | `ColoredBox` | Fills the box with a colour |
| `decorated(color:cornerRadius:borderWidth:borderColor:)` | `DecoratedBox` | Colour, rounded corners and a border |
| `opacity(_:)` | `Opacity` | 0 to 1 |
| `transformed(_:)` | `Transform` | `Matrix4` |
| `clipped()` | `ClipRect` | |
| `clipped(cornerRadius:)` | `ClipRRect` | |
| `clipped(path:)` | `ClipPath` | |
| `backdropFilter(_:)` | `BackdropFilter` | `ImageFilter`, for example a blur |
| `painted(_:)` | `CustomPaint` | A `CustomPainter` |
| `onTap(_:)` | `GestureDetector` | |
| `onDoubleTap(_:)` | `GestureDetector` | |
| `onLongPress(_:)` | `GestureDetector` | |
| `onVerticalDrag(update:end:)` | `GestureDetector` | |
| `onMagnify(_:)` | `GestureDetector` | Trackpad pinch only |
| `onPointerDown(_:)` | `Listener` | |
| `onScroll(_:)` | `Listener` | Scroll offsets |
| `hover(onEnter:onExit:)` | `MouseRegion` | |
| `cursor(_:)` | `MouseRegion` | `CursorShape` |
| `focused(_:)` | `Focus` | A `FocusNode` |
| `semantics(label:role:onTap:)` | `Semantics` | For VoiceOver |
| `accessibilityLabel(_:)` | `Semantics` | Label only; there is no hint yet |
| `cornerRadius(_:)` | `ClipRRect` | Clips the background too, as in SwiftUI |
| `border(_:width:)` | `DecoratedBox` | Uniform border, no fill; no per-side borders |
| `frame(minWidth:maxWidth:minHeight:maxHeight:)` | `ConstrainedBox` | Limits the size; the child is not stretched to fill a maximum |
| `overlay(_:)` | `Stack` | Draws the content on top; the child sets the size |
| `background(_:)` with a widget | `Stack` | Draws the content behind; the child sets the size |
| `id(_:)` | `Builder` | Gives a value key, so state survives a change of position |
| `tint(_:)` | `Theme` | Sets the accent for widgets below |
| `foregroundColor(_:)` | `DefaultTextStyle` | Text colour below; see the caveat below |
| `font(size:weight:family:)` | `DefaultTextStyle` | Text font below; see the caveat below |
| `bold()`, `italic()` | `DefaultTextStyle` | Text weight and slant below |
| `padding(_:_:)` with an `EdgeSet` | `Padding` | `.horizontal`, `.vertical`, `.top`, `.leading`, `.bottom`, `.trailing`, `.all`; the other sides get no padding |
| `frame(width:height:alignment:)` | `SizedBox` around `Align` | Fixed size; `alignment` places the child inside it |
| `scrollIndicators(_:)` | `ScrollView` | Only on `ScrollView`; shows or hides its scrollbar |

`expanded`, `flexible` and `positioned` set layout data that only a `Row`, `Column`, `Flex` or `Stack` reads. Placed anywhere else they have no effect on layout. Behaviour outside those parents is not tested.

Modifiers return `any Widget`, so a chain cannot call a method that exists only on the concrete widget type. **Font and colour caveat.** `foregroundColor`, `font`, `bold` and `italic` change the text style for every `Text` below them that has no `style` of its own. A `Text` with its own `style` ignores them. They do not affect images or other widgets, unlike SwiftUI, which applies `foregroundColor` more widely. They read the inherited style when the widget builds, so they still work when a parent changes the style.

`clipShape` for a circle is not included: a circle needs the child's size, which is only known at layout time, and `ClipPath` takes a fixed path.

## Writing your own widgets

- **A stateless component:** conform to `ComponentWidget` and implement `build(context:)`.

  ```swift
  struct Greeting: ComponentWidget {
      let name: String
      func build(context: any BuildContext) -> any Widget {
          Text("Hello, \(name)")
      }
  }
  ```

- **A component with state:** keep a model object (a `ChangeNotifier` or an `@Observed` model) and wrap the part that depends on it in `ListenableBuilder` or `ObservationBuilder`.

- **Children:** most layout widgets take `children: [any Widget]`, or a trailing `@WidgetBuilder` block. The builder supports `if`, `if`/`else` and `for`.

## Notes

- The parameter lists come from the source. Not every widget has its own test. The Todo app uses `Text`, `TextField`, `ListView.builder`, `Row`, `Column`, `Expanded`, `Padding`, `ColoredBox`, `SizedBox`, `GestureDetector`, `Semantics`, `Navigator` and `ListenableBuilder`. Check `Tests/` for coverage before relying on a widget you do not see in the examples.
- Parameter lists above are copied from the source at the time of writing. If one changes, the source is the authority.
