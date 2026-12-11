# Adiga widget reference

Every public widget in `AdigaFramework`, `AdigaMaterial` and `AdigaCupertino`, grouped by purpose. Each entry lists the constructor parameters as they appear in the source, and a short example. Parameters with a default can be left out. `key` is optional on every widget and is only needed to keep a widget's state when its position in the tree changes.

Widgets fall into three kinds:

- **Component widgets** (`ComponentWidget`) build other widgets from `build(context:)`. You write these yourself by conforming to `ComponentWidget`.
- **Render-object widgets** create a layout or paint object directly. They are the building blocks of the layout widgets below. Their names match the layout behaviour they give.
- **Inherited widgets** (`InheritedWidget`) share data with their descendants, such as `Theme` and `MediaQuery`.

For the protocol hierarchy and which package each widget belongs to, see [widget-hierarchy.md](widget-hierarchy.md).

Render objects (`RenderBox`, `RenderProxyBox` and the others) are internal. Use the widgets instead.

Callbacks are `@MainActor` closures. Colors use `Color`, lengths are `Double` in logical points, and insets use `EdgeInsets`.

---

## Catalog

| Group | Widgets |
|---|---|
| Text and editing | `Text`, `DefaultTextStyle`, `TextField`, `Image` |
| Layout: boxes | `Padding`, `SizedBox`, `ConstrainedBox`, `LimitedBox`, `FixedSize`, `PositionedAt`, `Container`, `ColoredBox`, `Align`, `Center`, `AspectRatio`, `FittedBox`, `LayoutBuilder` |
| Layout: flex and stacks | `Row`, `Column`, `Flex`, `Expanded`, `Flexible`, `Spacer`, `Stack`, `Positioned`, `Wrap` |
| Animation | `TweenAnimationBuilder`, `AnimatedOpacity`, `AnimatedPadding`, `AnimatedContainer`, `AnimationController`, `TickerScope` |
| Effects and clipping | `Filtered`, `Opacity`, `Transform`, `DecoratedBox`, `ClipRect`, `ClipRRect`, `ClipOval`, `ClipPath`, `BackdropFilter`, `CustomPaint` |
| Gestures and pointers | `GestureDetector`, `Listener`, `MouseRegion`, `IgnorePointer`, `Scrollbar` |
| Focus | `Focus`, `FocusAttach`, `ActivatingFocus`, `KeyboardShortcut` |
| Scrolling and lists | `ScrollView`, `CustomScrollView`, `ListView`, `GridView`, `LazyListView`, `ScrollController`, `Viewport`, `SliverList`, `SliverGrid`, `SliverToBoxAdapter`, `SliverPadding` |
| Navigation and overlays | `Navigator`, `NavigationController`, `NavigatorScope`, `Overlay` |
| State and builders | `ListenableBuilder`, `ObservationBuilder`, `Builder` |
| Inherited data | `Theme`, `EnvironmentScope`, `MediaQuery`, `Directionality` |
| Semantics | `Semantics` |
| Material | `MaterialTheme`, `Button`, `Switch`, `Checkbox`, `Radio`, `Slider`, `Tabs`, `Tooltip`, `Dropdown`, `Dialog`, `ContextMenu`, `ContextArea`, `AppBar`, `Scaffold`, `Card`, `Divider`, `ListTile` |
| Cupertino | `CupertinoTheme`, `CupertinoButton`, `CupertinoSwitch`, `CupertinoNavigationBar`, `CupertinoDialog` |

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
Image(
    key: Key? = nil,
    image: RasterImage,
    fit: BoxFit = .contain,
    repeatMode: ImageRepeat = .noRepeat,
    filterQuality: ImageFilterQuality = .nearest)
```

- `fit`: how the image fills its box (`.contain`, and the other `BoxFit` values).
- `repeatMode`: `.noRepeat`, `.repeatX`, `.repeatY` or `.repeatXY`. The image is tiled at the size `fit` gives it.
- `filterQuality`: `.nearest` (sharp, the default), `.linear` (smooth) or `.high` (cubic).

`repeatMode` and `filterQuality` take effect on the Skia backend, which the app assumes is present. The software backend draws one nearest-neighbour copy. Images are decoded with `SkiaImageCodec` in `AdigaSkia`, which reads PNG, JPEG, WebP, GIF, BMP and ICO.

---

## Native content

### `NativeWidget`

A box that shows content from outside the framework: an external Metal or Direct3D renderer, a video layer, a map. The embedder puts the native content **beneath** the framework's layer. The widget cuts a transparent hole in the frame where it sits, so the native content shows through, and widgets painted after it (for example later children of a `Stack`) draw on top.

```swift
NativeWidget(
    key: Key? = nil, id: String, width: Double? = nil, height: Double? = nil,
    onPointer: (@MainActor (PointerEvent) -> Void)? = nil)
```

- `id` names the native content. Keep it unique in the window.
- `width` and `height` default to filling the space offered.
- `onPointer` receives pointer events with `position` in the widget's own coordinates. A press starts a capture, so its moves and release arrive even when the pointer leaves the widget. Scroll, pinch and hover arrive while the pointer is over it. With a handler, the whole box takes hits, so widgets beneath it in a `Stack` no longer do. Without one, hits fall through.

**macOS** (Metal presentation): attach a `CALayer` under the widget's id. It is placed in the window's underlay, clipped to what the framework shows, and moves in the same frame as the hole.

```swift
let host = MacHost(config: WindowConfig(title: "Map", width: 640, height: 420))
host.attachNativeLayer(mapLayer, id: "map")     // mapLayer: any CALayer, drawn by an external renderer
let runtime = AppRuntime(
    widget: app, host: host, surface: host.surface, backend: SkiaBackend(), background: .transparent)
```

**Windows** (`.d3d12Layered` presentation): the frame becomes a premultiplied-alpha swap chain in a DirectComposition tree. Make visuals with the window's device, give them content, and attach them under the widget's id. `onNativeLayerPlaced` reports the rectangle in device pixels, so the content can size its swap chain.

```swift
let host = Win32Host(config: WindowConfig(title: "Map", width: 640, height: 420), presentation: .d3d12Layered)
// With host.compositionDevice (an IDCompositionDevice*): create a visual, call SetContent on it, then
host.attachNativeVisual(visual, id: "map")
host.onNativeLayerPlaced = { id, deviceRect in /* resize the content's swap chain to deviceRect */ }
```

**Linux** (Wayland): give the host a `wl_surface` of your own, made with `connection.compositor`. It becomes a subsurface placed below the window's surface. The window's frame is already premultiplied ARGB, so the hole shows it. `onNativeLayerPlaced` reports the rectangle in logical points (multiply by `host.window.scale` for device pixels).

```swift
let host = try WaylandHost(config: WindowConfig(title: "Map", width: 640, height: 420))
let mapSurface = wl_compositor_create_surface(host.connection.compositor)!   // draw into it with EGL or Vulkan
host.attachNativeSurface(mapSurface, id: "map", synchronized: false)
host.onNativeLayerPlaced = { id, logicalRect in /* resize the content's buffer */ }
```

Use `NativeWidget` the same way on all three:

```swift
Stack(fit: .expand) {
    NativeWidget(id: "map", onPointer: { event in /* pan the map */ })
    Positioned(right: 8, top: 8, child: Button("Zoom"))
}
```

Limits:
- The native content is always beneath the framework's pixels. It can't draw over a widget.
- The reported rectangle and clip follow the offsets, transforms and clip boxes above the widget, as bounding boxes. A rotated widget's native content is not rotated, and a clip path clips to its bounds.
- Keys are not forwarded. Put the widget under a `Focus` for key input.
- The hole uses `BlendMode.clear`, which the Skia and software backends support. Run with a transparent `background`.
- macOS needs `.metal` presentation. Windows needs `.d3d12Layered`. Linux needs a compositor with `wl_subcompositor`. Other hosts ignore the layers.
- On Windows, a transparent area with no native visual shows the window's backdrop.
- On Linux the compositor cannot clip a subsurface, so a clip above the widget is not applied: the surface shows whole, and is hidden only when the clip leaves nothing of the widget. A hidden surface is moved far off screen.
- On Linux the host gives the native surface an empty input region, so the window receives every pointer event.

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

For insets by reading order, use `DirectionalPadding` with `EdgeInsetsDirectional`. `start` is the left in left-to-right text and the right in right-to-left text. The direction comes from the nearest `Directionality`, which defaults to `.ltr`:

```swift
DirectionalPadding(padding: EdgeInsetsDirectional(top: 8, start: 16, bottom: 8, end: 0), child: Text("Hello"))
Directionality(direction: .rtl, child: app)
```

### `SizedBox`

A fixed-size box, or a spacer when it has no child.

```swift
SizedBox(key: Key? = nil, width: Double? = nil, height: Double? = nil, child: (any Widget)? = nil)
```

```swift
SizedBox(height: 12)                       // vertical gap
SizedBox(width: 64, height: 36, child: button)
```

- `SizedBox.expand(child:)` takes all the space its parent offers, in both directions.
- `SizedBox.shrink(child:)` takes no space.
- A nil dimension is left to the parent, so `SizedBox(height: 64)` does not stretch its child's width. Use `crossAxisAlignment: .stretch` in a `Column` for that.

### `ConstrainedBox`

Limits the child's size to the given `BoxConstraints`.

```swift
ConstrainedBox(key: Key? = nil, constraints: BoxConstraints, child: (any Widget)? = nil)
```

### `Container`

A convenience box that combines alignment, padding, a fill or decoration, size limits, margin and a transform around a child. It wraps, from the inside out: the child, `Align`, `Padding`, `DecoratedBox` or `ColoredBox`, `ConstrainedBox`, `Padding` for the margin, and `Transform`.

```swift
Container(
    key: Key? = nil,
    alignment: Alignment? = nil,
    padding: EdgeInsets? = nil,
    color: Color? = nil,
    decoration: BoxDecoration? = nil,
    foregroundDecoration: BoxDecoration? = nil,
    width: Double? = nil,
    height: Double? = nil,
    constraints: BoxConstraints? = nil,
    margin: EdgeInsets? = nil,
    transform: Matrix4? = nil,
    transformAlignment: Alignment = .center,
    child: (any Widget)? = nil)
```

- `alignment`: places the child inside the box.
- `padding`: space between the fill and the child.
- `color`: a solid fill. Use `decoration` for a border or rounded corners. Do not set both `color` and `decoration.color`.
- `decoration`: a `BoxDecoration` with `color`, `cornerRadius`, `borderWidth`, `borderColor` and `shadow`. Gradients and per-side borders are not supported.
- `width`, `height`, `constraints`: size limits. `width` and `height` pin that dimension inside `constraints`.
- `margin`: space outside the box, which the fill does not cover.
- `transform` and `transformAlignment`: a matrix applied when painting. Layout is unchanged.

A child-less container with no bounded size expands to the largest size its parent allows, so `Container(color: Colors.blue)` fills the space it is given. A child-less container with both `width` and `height` takes that size.

```swift
Container(
    width: 120,
    height: 64,
    decoration: BoxDecoration(color: Colors.blue, cornerRadius: 8),
    child: Text("Save").centered())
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

### `FixedSize` and `PositionedAt`

`FixedSize` lets the child take its ideal size on one or both axes. `PositionedAt` centres the child at a point in the space the parent gives. They back the `fixedSize` and `position` modifiers.

```swift
FixedSize(key: Key? = nil, horizontal: Bool = true, vertical: Bool = true, child: (any Widget)? = nil)
PositionedAt(key: Key? = nil, x: Double, y: Double, child: (any Widget)? = nil)
```

### `LimitedBox`

Caps the child's size only on an axis where the parent leaves the size unbounded, for example inside a `ScrollView`. On a bounded axis it does nothing. `Container` uses it, so a child-less `Container` fills its parent without becoming infinite.

```swift
LimitedBox(key: Key? = nil, maxWidth: Double = .infinity, maxHeight: Double = .infinity, child: (any Widget)? = nil)
```

### `AspectRatio`

Sizes the child to a width-to-height ratio.

```swift
AspectRatio(key: Key? = nil, aspectRatio: Double, child: (any Widget)? = nil)
```

The child gets the largest width that keeps the ratio inside the constraints, so a bounded height that is smaller wins. The ratio holds whenever the constraints allow it. If they cannot (for example a minimum width that needs a taller box than the maximum height allows), the size is clamped and the ratio is lost.

### `FittedBox`

Scales the child to fit its box.

```swift
FittedBox(key: Key? = nil, fit: BoxFit = .contain, alignment: Alignment = .center, child: (any Widget)? = nil)
```

- `fit`: `.contain`, `.cover`, `.fill`, `.none`, or `.scaleDown`. `.scaleDown` behaves like `.contain` but never enlarges the child.
- `alignment`: where the scaled child sits in the box. Centred by default.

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
Row(key: Key? = nil, mainAxisAlignment: MainAxisAlignment = .start, crossAxisAlignment: CrossAxisAlignment = .start, spacing: Double = 0, children: [any Widget] = [])
Column(key: Key? = nil, mainAxisSize: MainAxisSize = .max, mainAxisAlignment: MainAxisAlignment = .start, crossAxisAlignment: CrossAxisAlignment = .start, spacing: Double = 0, children: [any Widget] = [])
Flex(key: Key? = nil, direction: Axis, mainAxisSize: MainAxisSize = .max, mainAxisAlignment: MainAxisAlignment = .start, crossAxisAlignment: CrossAxisAlignment = .start, spacing: Double = 0, children: [any Widget] = [])
```

- `mainAxisAlignment` places the children along the line when there is space left over: `.start`, `.end`, `.center`, `.spaceBetween` (one child sits at the start), `.spaceAround` or `.spaceEvenly`.
- `spacing` is a fixed gap between neighbouring children, in points. It is reserved before flex children share the rest, and it adds to any gap from `mainAxisAlignment`. The default is 0.
- `crossAxisAlignment` places each child across the line: `.start`, `.end`, `.center`, or `.stretch`. `.stretch` makes each child as tall (in a `Row`) or as wide (in a `Column`) as the line, when that size is bounded. A child-less `ColoredBox` fills it, so a column of colour bars takes the column's width.
- `mainAxisSize: .min` makes the line only as long as its children, so there is no space to align into.

Each form also takes the children as a trailing `@WidgetBuilder` block.

```swift
Column {
    Text("Title")
    SizedBox(height: 12)
    Text("Body")
}

Column(crossAxisAlignment: .stretch) {
    ColoredBox(color: Colors.black).sized(height: 64)
    Text("Caption")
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
Stack(key: Key? = nil, alignment: Alignment = .topLeft, fit: StackFit = .loose, children: [any Widget] = [])
Stack(key: Key? = nil, alignment: Alignment = .topLeft, fit: StackFit = .loose) { /* @WidgetBuilder content */ }
```

- `alignment`: where children that are not `Positioned` sit inside the stack.
- `fit`: how those children are constrained. `.loose` lets them be smaller than the stack, `.expand` forces them to the stack's biggest bounded size, and `.passthrough` gives them the stack's own constraints.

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
    alignment: WrapAlignment = .start,
    runAlignment: WrapAlignment = .start,
    crossAlignment: WrapCrossAlignment = .start,
    children: [any Widget] = [])
```

- `alignment`: spreads the children along each run, measured against the longest run.
- `runAlignment`: spreads the runs across the cross axis, when the box is taller or wider than the runs need.
- `crossAlignment`: places each child across its run: `.start`, `.end` or `.center`.

---

## Animation

Animations follow Flutter. A change in a value runs over a duration, one step per frame. A tree that no runtime drives (no `TickerScope`) jumps straight to the new value.

### `TweenAnimationBuilder`

Animates from the last `value` to the new one whenever it changes, and builds with the value in between. The first build shows `value` as is. `Value` must be `Lerpable` (`Double`, `Offset`, `Size`, `Rect`, `EdgeInsets`, `Color`, or your own).

```swift
TweenAnimationBuilder(
    key: Key? = nil, value: Value, duration: Duration, curve: Curve = .linear,
    builder: (any BuildContext, Value) -> any Widget)
```

### `AnimatedOpacity`, `AnimatedPadding`, `AnimatedContainer`

`Opacity`, `Padding` and a sized, coloured box that move to new values over `duration`. A nil `width`, `height` or `color` on `AnimatedContainer` is not animated.

```swift
AnimatedOpacity(key: Key? = nil, opacity: Double, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil)
AnimatedPadding(key: Key? = nil, padding: EdgeInsets, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil)
AnimatedContainer(
    key: Key? = nil, width: Double? = nil, height: Double? = nil, color: Color? = nil,
    padding: EdgeInsets = .zero, duration: Duration, curve: Curve = .linear, child: (any Widget)? = nil)
```

### `TickerScope`

Tells animations below it which scheduler drives them. `runApp` installs one that ticks once per frame. In a test, supply a manual scheduler to step time. Without a scope, animated widgets jump to their final value.

```swift
TickerScope(key: Key? = nil, scheduler: any TickerScheduler, child: (any Widget)? = nil)
```

### `AnimationController`

For animations you drive yourself. It is a `ChangeNotifier`, so `ListenableBuilder(listenable: controller)` rebuilds on each step. Create it where it lives as long as its widget, with `context.tickerScheduler`, and call `dispose()` when the widget goes away.

```swift
let controller = AnimationController(scheduler: context.tickerScheduler, duration: .milliseconds(300))
controller.forward()               // or reverse(), animate(to:curve:), repeat(reverse:), stop(), reset()
let width = Tween(begin: 100.0, end: 200.0).transform(Curve.easeInOut.transform(controller.value))
```

`Curve` has `linear`, `easeIn`, `easeOut`, `easeInOut`, `fastOutSlowIn`, `bounceOut`, `cubic(a, b, c, d)`, `flipped` and `interval(begin, end)`.

---

## Effects and clipping

These change how a child is drawn without changing its layout.

### `Filtered`

Draws the child through a colour filter and an image filter (Flutter's `ColorFiltered` and `ImageFiltered`). Layout and hit testing are the child's.

```swift
Filtered(key: Key? = nil, colorFilter: ColorFilter? = nil, imageFilter: ImageFilter? = nil, child: (any Widget)? = nil)
```

`ColorFilter` has `.modulate(Color)`, `.grayscale`, `.matrix([Double])` (4x5, row-major, 20 values, channels in 0...1) and the builders `.saturation(_:)`, `.brightness(_:)`, `.contrast(_:)` and `.hueRotation(_:)`.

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

Draws a background colour or gradient, a border, and an optional shadow.

```swift
DecoratedBox(
    key: Key? = nil,
    color: Color? = nil,
    cornerRadius: Double = 0,
    borderWidth: Double = 0,
    borderColor: Color = .black,
    shadow: Shadow? = nil,
    cornerRadii: CornerRadii? = nil,
    sides: BorderSides? = nil,
    gradient: LinearGradient? = nil,
    radialGradient: RadialGradient? = nil,
    sweepGradient: SweepGradient? = nil,
    paintsForeground: Bool = false,
    child: (any Widget)? = nil)
```

- `cornerRadii`: a radius for each corner (`CornerRadii(topLeft:topRight:bottomRight:bottomLeft:)`). It overrides `cornerRadius`.
- `sides`: a width and colour for each edge (`BorderSides(top:right:bottom:left:)` with `BorderSide(width:color:)`). It overrides `borderWidth` and `borderColor`. When the edges differ, the corners are square.
- `gradient`: a `LinearGradient(begin:end:colors:stops:)`, which replaces `color` as the fill. `begin` and `end` are alignments in the box.
- `radialGradient`: a `RadialGradient(center:radius:colors:stops:)`. `radius` is a fraction of the shorter side.
- `sweepGradient`: a `SweepGradient(center:startAngle:endAngle:colors:stops:)`, with angles in radians.

When several gradients are set, the linear one wins, then the radial one, then the sweep one. Each replaces `color` as the fill.
- `paintsForeground`: draws the decoration over the child instead of under it.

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

### `IgnorePointer`

While `ignoring` is true the child still lays out and paints, but pointer events pass through it to widgets behind.

```swift
IgnorePointer(key: Key? = nil, ignoring: Bool, child: (any Widget)? = nil)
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

### `ActivatingFocus`

A focusable area that runs `onActivate` when Enter or Space is pressed while it has focus. A tap gives it focus, as with `Focus`. Keep `node` across rebuilds so focus stays on the same control. The Material and Cupertino buttons use it.

```swift
ActivatingFocus(key: Key? = nil, node: FocusNode, onActivate: @escaping @MainActor () -> Void, child: (any Widget)? = nil)
```

### `KeyboardShortcut`

A window-level shortcut: runs `action` when a key is pressed anywhere in the window, with or without keyboard focus, while the widget is in the tree.

```swift
KeyboardShortcut(key: Key? = nil, shortcutKey: String, modifiers: Set<String> = [], action: @escaping @MainActor () -> Void, child: (any Widget)? = nil)

// Modifiers:
Text("Save").keyboardShortcut("s", modifiers: [Shortcut.command]) { save() }
Button("Save", onPressed: save).keyboardShortcut("s", modifiers: [Shortcut.command])   // Material: presses the button

// With the KeyboardKey enum instead of strings:
Button("OK", onPressed: confirm).keyboardShortcut(.enter)
Text("Save").keyboardShortcut(.s, modifiers: [Shortcut.command]) { save() }
```

`KeyboardKey` lists the keys: `.enter`, `.tab`, `.space`, `.backspace`, `.escape`, `.delete`, `.home`, `.end`, `.pageUp`, `.pageDown`, the four arrows, `.a` to `.z`, `.zero` to `.nine`, and `.comma`, `.period`, `.slash`, `.backslash`, `.semicolon`, `.quote`, `.minus`, `.equal`, `.leftBracket`, `.rightBracket`, `.backtick`. Function keys and Insert are not reported by the hosts yet, so they are not included. The string form still works for any other key name.

- A focused widget gets the key first, so a `TextField` keeps the characters it types. Then the window-level shortcuts run, then Tab handling.
- Modifiers must match exactly: `Shortcut.command`, `Shortcut.shift`, `Shortcut.option`, `Shortcut.control`. Letters ignore case. Key names are the platform's, such as `"Enter"`, `"Escape"`, `"ArrowUp"`.
- The shortcut is active only while the widget is mounted. If two use the same key, the one mounted first runs.
- The Material `Button.keyboardShortcut(_:modifiers:)` runs the button's `onPressed` and does nothing when the button is disabled. Call it on the `Button` itself, before other modifiers. It gives no pressed-state animation.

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

`scrollDirection: .horizontal` stacks the rows left to right. A horizontal list scrolls with the horizontal wheel or trackpad, or with a wheel that reports only vertical movement. It has no scrollbar yet, and it does not respond to horizontal drags. `ListView.builder` is vertical only.

```swift
ListView(key: Key? = nil, controller: ScrollController, scrollDirection: Axis = .vertical, children: [any Widget] = [])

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

Provides an accent colour, the surface colours and named text styles to the widgets below it. Only `accent` is required; the rest default to a light or dark set from `brightness`.

```swift
Theme(
    key: Key? = nil, accent: Color, brightness: Brightness = .light,
    background: Color? = nil, surface: Color? = nil, onSurface: Color? = nil, error: Color? = nil, divider: Color? = nil,
    textTheme: TextTheme? = nil, child: (any Widget)? = nil)
```

`TextTheme` has `headline`, `title`, `body`, `label` and `caption` styles. `TextTheme.standard(color:)` gives the defaults. Read the theme with `context.theme`.

### `EnvironmentScope`

Makes an `EnvironmentValues` set available to its subtree. Descendants read a value with `@Environment(\.keyPath)`, and a changed set rebuilds them. A nested scope replaces the whole set: it does not inherit keys it leaves unset, so pass the outer values through.

```swift
EnvironmentScope(key: Key? = nil, values: EnvironmentValues, child: (any Widget)? = nil)
```

### `MediaQuery`

Provides the window size, device pixel ratio, dark-mode flag, safe-area insets and text scale. Read it through `MediaQueryData`.

```swift
MediaQuery(key: Key? = nil, data: MediaQueryData, child: (any Widget)? = nil)
MediaQueryData(size: Size, devicePixelRatio: Double, isDarkMode: Bool, safeAreaInsets: EdgeInsets = .zero, textScaleFactor: Double = 1)
```

`platformBrightness` gives the appearance as a `Brightness`. No host reports real safe-area or text-scale values yet.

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

## Material widgets (`AdigaMaterial`)

A separate package, `Packages/AdigaMaterial`, with the module `AdigaMaterial`. Add it with `import AdigaMaterial`. The widgets follow Material 3 colours and type from `MaterialTheme`, or the light baseline when no theme is above them. Put a `MaterialTheme` above the app to change them.

Limits (see [writing-an-app.md](writing-an-app.md) section 13): the dropdown and tooltip push content down instead of floating over it, and the slider supports drag but not tap. Switches, checkboxes, radios and sliders use the button accessibility role.

### `MaterialTheme`

Provides the colour scheme and type scale to a subtree. Read them with `context.materialColors` and `context.materialTypography`.

```swift
MaterialTheme(key: Key? = nil, colorScheme: ColorScheme = .light, typography: Typography = .standard, child: (any Widget)? = nil)
```

- `colorScheme`: the colour roles, such as `primary`, `surface` and `error`. `ColorScheme.light`, `.dark` and `ColorScheme.baseline(isDark:)` are provided.
- `typography`: the type scale, from `displayLarge` to `labelSmall`. `Typography.standard` is the default.

### `Button`

A text button in one of three styles.

```swift
Button(_ label: String, style: ButtonStyle = .filled, key: Key? = nil, onPressed: (@MainActor () -> Void)? = nil)
```

- `style`: `.filled` for the main action, `.outlined` for a secondary one, `.text` for a low-emphasis one.
- `onPressed`: nil disables the button.

```swift
Button("Save", style: .filled) { save() }
```

### `Switch`

```swift
Switch(value: Bool, label: String? = nil, key: Key? = nil, onChanged: (@MainActor (Bool) -> Void)? = nil)
```

### `Checkbox`

```swift
Checkbox(checked: Bool, label: String? = nil, key: Key? = nil, onChanged: (@MainActor (Bool) -> Void)? = nil)
```

### `Radio`

One choice in a group. Keep one `selected` per group, and set it in `onSelected`.

```swift
Radio(selected: Bool, label: String? = nil, key: Key? = nil, onSelected: (@MainActor () -> Void)? = nil)
```

### `Slider`

A horizontal slider from 0 to 1. Drag the thumb, or tap the track to set the value where it landed. Screen readers get the slider role with the value as a percentage.

```swift
Slider(key: Key? = nil, value: Double, width: Double = 240, label: String = "Slider", onChanged: (@MainActor (Double) -> Void)? = nil)
```

- `value`: clamped to 0...1.
- `label`: read by screen readers, such as "Volume".

### `Tabs`

A tab bar with a body for each tab. Only the selected body is shown.

```swift
Tabs(key: Key? = nil, labels: [String], selected: Int, bodies: [any Widget], onSelected: (@MainActor (Int) -> Void)? = nil)
```

- `bodies`: same count and order as `labels`.

### `Tooltip`

Shows `message` below `child` while the pointer is over it, after `waitDuration`.

```swift
Tooltip(key: Key? = nil, message: String, waitDuration: Duration = .milliseconds(500), overlay: OverlayController? = nil, child: any Widget)
```

- `waitDuration`: how long the pointer must stay before the bubble shows. Leaving earlier cancels it. `.zero` shows at once.
- `overlay`: with an `OverlayController` whose `Overlay` is above the tooltip, the bubble floats over the content and takes no pointer events. With nil it is part of the layout and pushes `child` down.

### `Dropdown`

A closed field that opens a list of options.

```swift
Dropdown(key: Key? = nil, options: [String], selected: Int?, placeholder: String = "Choose", overlay: OverlayController? = nil, onChanged: (@MainActor (Int) -> Void)? = nil)
```

- `overlay`: with an `OverlayController` whose `Overlay` is above the dropdown, the list floats over the content under the field, and a tap outside it closes it. With nil the list opens in the layout and pushes content down.

- `selected`: the index of the chosen option, or nil.
- `onChanged`: receives the index of the picked option.

### `Dialog` and `showDialog`

A modal dialog with a title, a message and buttons. Put it in the tree yourself, or call `showDialog`, which inserts it through the overlay and returns its `OverlayEntry`.

```swift
Dialog(
    key: Key? = nil,
    title: String,
    message: String,
    actions: [DialogAction] = [],
    barrierDismissible: Bool = true,
    onDismiss: (@MainActor () -> Void)? = nil)

showDialog(title: String, message: String, actions: [DialogAction] = [], barrierDismissible: Bool = true) -> OverlayEntry
```

Both also have a block form that replaces `message` with several widgets stacked in a column:

```swift
Dialog(title: "Confirm", actions: [DialogAction("OK")]) {
    Text("First line")
    Text("Second line")
}
showDialog(title: String, actions: [DialogAction] = [], barrierDismissible: Bool = true, @WidgetBuilder content: () -> [any Widget]) -> OverlayEntry
```

- `DialogAction(_ label: String, onPressed: (@MainActor () -> Void)? = nil)`: the last action is the usual confirm button.

### `ContextMenu` and `ContextArea`

A menu of items at a position. `ContextArea` opens it on a right click over `child`.

```swift
ContextMenu(key: Key? = nil, position: Offset, items: [MenuItem], onDismiss: (@MainActor () -> Void)? = nil)
ContextArea(key: Key? = nil, controller: OverlayController, items: [MenuItem], child: any Widget)
```

- `MenuItem(_ label: String, onPressed: (@MainActor () -> Void)? = nil)`.
- `showContextMenu(at: Offset, items: [MenuItem]) -> OverlayEntry` opens the menu through the overlay.

### `AppBar`

The bar at the top of a scaffold.

```swift
AppBar(_ title: String, key: Key? = nil, leading: (any Widget)? = nil, actions: [any Widget] = [],
       backgroundColor: Color? = nil, foregroundColor: Color? = nil)
```

- `leading`: for example a back button, or nil.
- `actions`: widgets at the trailing edge.
- `backgroundColor`: the bar's fill; nil uses the theme surface colour. `AppBar("Home").background(.blue)` sets it too, so the modifier colours the bar itself. Call it on the `AppBar` before other modifiers, because after another modifier the value is no longer an `AppBar` and the generic `background` is used.
- `foregroundColor`: the title colour; nil uses on-surface.
- The row content is centred vertically in the 64-point bar.

### `Scaffold`

The page layout: an optional app bar above a body.

```swift
Scaffold(key: Key? = nil, appBar: (any Widget)? = nil, body: any Widget)
Scaffold(key: Key? = nil, appBar: (any Widget)? = nil, @WidgetBuilder body: () -> [any Widget])
```

The block form stacks several widgets in a column.

```swift
Scaffold(
    appBar: AppBar("Todos"),
    body: Text("Hello"))
```

### `Card`

A raised surface around `child`, with 16 points of padding.

```swift
Card(key: Key? = nil, child: any Widget)
Card(key: Key? = nil, @WidgetBuilder child: () -> [any Widget])
```

The block form stacks several widgets in a column.

### `Divider`

A one-point line in the outline colour.

```swift
Divider(key: Key? = nil)
```

### `ListTile`

A row with a title, an optional subtitle and an optional tap action.

```swift
ListTile(_ title: String, subtitle: String? = nil, key: Key? = nil, onTap: (@MainActor () -> Void)? = nil)
```

---

## Cupertino widgets (`AdigaCupertino`)

A separate package, `Packages/AdigaCupertino`, with the module `AdigaCupertino`. Add it with `import AdigaCupertino`. The widgets use the Apple system colours from `CupertinoTheme`, in the light or the dark appearance. With no `CupertinoTheme` above them they follow the system appearance from `MediaQuery`.

### `CupertinoTheme`

Provides the accent, background, label colours, body text style, switch tracks, alert background, separator and destructive colour to a subtree. Read it with `context.cupertinoTheme`. `CupertinoTheme.dark()` gives the dark set, and `CupertinoTheme.system(_:child:)` the set for a `Brightness`.

```swift
CupertinoTheme(
    key: Key? = nil,
    primary: Color = CupertinoColors.systemBlue,
    background: Color = CupertinoColors.systemGroupedBackground,
    label: Color = CupertinoColors.labelColor,
    body: TextStyle = TextStyle(fontSize: 17, color: CupertinoColors.labelColor),
    switchOnTrack: Color = CupertinoColors.systemGreen,
    switchOffTrack: Color = CupertinoColors.switchOffTrack,
    alertBackground: Color = CupertinoColors.alertBackground,
    separator: Color = CupertinoColors.separator,
    destructive: Color = CupertinoColors.systemRed,
    brightness: Brightness = .light,
    child: (any Widget)? = nil)
```

`CupertinoColors` holds the light colours: `systemBlue`, `systemGroupedBackground`, `labelColor`, `systemGreen`, `switchOffTrack`, `white`, `systemRed`, `alertBackground`, `separator`. `CupertinoColors.Dark` holds the dark ones.

### `CupertinoButton`

A text button. While pressed it fades to 40 percent. With `onPressed` nil it is drawn at 30 percent and ignores the pointer.

```swift
CupertinoButton(_ label: String, style: CupertinoButtonStyle = .plain, key: Key? = nil, onPressed: (@MainActor () -> Void)? = nil)
```

- `style`: `.plain` (blue text) or `.filled` (white text on a blue rounded rectangle).

### `CupertinoSwitch`

```swift
CupertinoSwitch(key: Key? = nil, value: Bool, onChanged: (@MainActor (Bool) -> Void)? = nil)
```

### `CupertinoNavigationBar`

The bar at the top of a page, with the title centred.

```swift
CupertinoNavigationBar(_ title: String, key: Key? = nil, leading: (any Widget)? = nil, trailing: (any Widget)? = nil)
```

### `CupertinoDialog` and `showCupertinoDialog`

An alert with a title, a message and buttons. `showCupertinoDialog` inserts it through the overlay and returns its `OverlayEntry`.

```swift
CupertinoDialog(
    key: Key? = nil,
    title: String,
    message: String,
    actions: [CupertinoDialogAction] = [],
    barrierDismissible: Bool = true,
    onDismiss: (@MainActor () -> Void)? = nil)

showCupertinoDialog(title: String, message: String, actions: [CupertinoDialogAction] = [], barrierDismissible: Bool = true) -> OverlayEntry
```

- `CupertinoDialogAction(_ label: String, isDestructive: Bool = false, onPressed: (@MainActor () -> Void)? = nil)`: a destructive action is drawn in red.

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
| `onAppear(_:)` | `ComponentWidget` | Runs once on the main actor after the first build, so it may change `@State` |
| `onDisappear(_:)` | `ComponentWidget` | Runs when the widget leaves the tree |
| `onChange(of:initial:_:)` | `ComponentWidget` | Runs `(old, new)` after a build where the value changed; not on the first build unless `initial` |
| `task(priority:_:)` | `ComponentWidget` | Starts an async job on mount and cancels it on unmount |
| `fixedSize(horizontal:vertical:)` | `FixedSize` | Child takes its ideal size on the chosen axes |
| `position(x:y:)` | `PositionedAt` | Centres the child at a point; needs bounded space from the parent |
| `containerRelativeFrame(_:count:span:spacing:alignment:)` | `LayoutBuilder` + `SizedBox` | Share of the offered width or height; `AxisSet` picks the axes |
| `colorMultiply(_:)` | `Filtered` | Multiplies colours by a colour |
| `grayscale(_:)`, `saturation(_:)`, `brightness(_:)`, `contrast(_:)`, `hueRotation(_:)` | `Filtered` | Colour-matrix filters (`ColorFilter.matrix`); hue is in radians |
| `colorFilter(_:)` | `Filtered` | Any `ColorFilter` |
| `blur(radius:)` | `Filtered` | Skia blurs; the software backend (tests, goldens) does not |
| `foregroundStyle(_:)` | as `foregroundColor` | Colours only; same as `foregroundColor` |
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

`clipShape(.circle)` is available. It uses `ClipOval`, which takes the child's size at layout time.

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

`RootWidget` sits at the top of every tree. `runApp` creates it, so apps do not construct one.

- The parameter lists come from the source. Not every widget has its own test. The Todo app uses `Text`, `TextField`, `ListView.builder`, `Row`, `Column`, `Expanded`, `Padding`, `ColoredBox`, `SizedBox`, `GestureDetector`, `Semantics`, `Navigator` and `ListenableBuilder`. Check `Tests/` for coverage before relying on a widget you do not see in the examples.
- Parameter lists above are copied from the source at the time of writing. If one changes, the source is the authority.
