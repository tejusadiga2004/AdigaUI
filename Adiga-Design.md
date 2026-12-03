# Adiga UI Framework — Detailed Design (v0.1 Draft)

Swift-native, platform-independent, Flutter-style declarative UI framework with its own rendering pipeline.

## 0. Assumptions (labelled)

- A1: Swift 6.x toolchain; strict concurrency enabled.
- A2: **v1 targets desktop only: macOS, Windows, Linux.** iOS, Android and Web (WASM) are deferred; the platform abstraction stays mobile/web-capable. Swift toolchain availability on each target is an external dependency.
- A7: Swift and OS minimums = latest stable release of each at development time (exact versions: Data unavailable; pin in `Package.swift` and CI at M0).
- A3: Adiga draws every pixel itself (no native widgets), like Flutter.
- A4: Default GPU renderer is Skia (Ganesh→Graphite). Impeller is an optional later backend (see §8).
- A5: Core has no dependency on Apple-only frameworks (no UIKit/AppKit/CoreGraphics/Combine/SwiftUI).
- A6: Roadmap durations are assumptions, not validated estimates.

## 1. Goals / Non-goals

Goals: single codebase on all desktop platforms (macOS, Windows, Linux); Flutter's three-tree model; 60/120 fps; pluggable renderer and platform embedder; type-safe Swift DSL; headless testability; accessibility.

Non-goals (v1): animation (see §11), mobile and web targets, native widget embedding, hot reload parity with Dart VM, 3D scene graph, in-framework networking.

## 2. Layered Architecture

```
┌────────────────────────────────────────────────────────────┐
│ App code (Swift)                                           │
├────────────────────────────────────────────────────────────┤
│ AdigaMaterial / AdigaCupertino   (design-system widgets)   │
│ AdigaWidgets   (Container, Row, Column, Text, ListView…)   │
├────────────────────────────────────────────────────────────┤
│ AdigaFramework: Widget ─▶ Element ─▶ RenderObject          │
│   BuildOwner · PipelineOwner · Scheduler · Gestures · Anim │
├────────────────────────────────────────────────────────────┤
│ AdigaGraphics: Canvas · Paint · Path · Layer tree · Scene  │
│ AdigaText: Paragraph, shaping, fonts                       │
├────────────────────────────────────────────────────────────┤
│ AdigaRenderer (protocol)  ◀── Skia | Metal | Vulkan |      │
│                               Software                     │
├────────────────────────────────────────────────────────────┤
│ AdigaPlatform (protocol)  ◀── macOS | iOS | Win32 | Wayland│
│  window, vsync, input, clipboard, a11y, IME  X11 | Android │
│                                              | Web         │
└────────────────────────────────────────────────────────────┘
```

Rule: dependencies point downward only. `AdigaFramework` never imports a backend or platform module; the embedder injects them at startup.

## 3. SwiftPM Module Layout

| Module | Responsibility | Depends on |
|---|---|---|
| `AdigaFoundation` | Geometry (Offset, Size, Rect, Matrix4), Color, Listenable, Diagnostics, Clock | stdlib, FoundationEssentials |
| `AdigaGraphics` | Canvas, Paint, Path, Picture/DisplayList, Layer tree | Foundation |
| `AdigaText` | TextStyle, Paragraph, font manager, shaping interface | Graphics |
| `AdigaFramework` | Widget/Element/RenderObject, owners, scheduler, gestures | Graphics, Text |
| `AdigaWidgets` | Basic, layout, scrolling widgets | Framework |
| `AdigaMaterial` / `AdigaCupertino` (**separate packages**, own repos/versioning) | Design-system widgets/theme | Widgets |
| `AdigaRenderer` | `RenderBackend` protocol, raster thread | Graphics |
| `AdigaSkia` | C/C++ shim (`CSkia`) + Swift wrapper | Renderer |
| `AdigaMetal`, `AdigaVulkan`, `AdigaSoftware` | Other backends | Renderer |
| `AdigaPlatform` | `PlatformHost` protocol, event types | Foundation |
| `AdigaEmbedder{Mac,Win,Wayland,X11}` (v1); `{iOS,Android,Web}` deferred | Per-OS hosts | Platform, Renderer |
| `AdigaTesting` | Headless host, golden tests, `WidgetTester` | Framework |
| `adiga` (CLI) | create/run/build/doctor | — |

## 4. The Three Trees

### 4.1 Roles

| Tree | Type | Lifetime | Purpose |
|---|---|---|---|
| Widget | `struct` conforming to `Widget` | Immutable; rebuilt as needed | Declarative configuration |
| Element | `final class` subclasses of `Element` | Long-lived, mutable | Instance of a widget in the tree; holds `State`; reconciles |
| RenderObject | `class` subclasses of `RenderObject` | Long-lived | Layout, paint, hit-test, semantics |

Widgets are cheap value types (a Swift advantage). Elements are the diffing mechanism. RenderObjects hold the expensive state.

### 4.2 Core Protocols/Classes

```swift
public protocol Widget {
    var key: Key? { get }
    func createElement() -> Element
}

public protocol ComponentWidget: Widget {          // replaces Stateless/StatefulWidget
    @WidgetBuilder func build(context: BuildContext) -> any Widget
    func initState(context: BuildContext)           // optional lifecycle hooks (default no-op)
    func dispose()
}
// Stateful widgets are plain structs: any ComponentWidget that declares
// @State (or other DynamicProperty) wrappers is stateful. See §4.7.
// `StatefulWidget`/`State<W>` classes are NOT part of the design.
public protocol RenderObjectWidget: Widget {
    func createRenderObject(context: BuildContext) -> RenderObject
    func updateRenderObject(context: BuildContext, renderObject: RenderObject)
}
public protocol InheritedWidget: Widget {
    var child: any Widget { get }
    func updateShouldNotify(_ old: Self) -> Bool
}
```

Swift specifics:
- `canUpdate`: `ObjectIdentifier(type(of: a)) == ObjectIdentifier(type(of: b)) && a.key == b.key`.
- `Key` = `struct Key: Hashable { let id: AnyHashable }`; `GlobalKey` backed by an element registry.
- `any Widget` existentials at tree boundaries; generics inside leaf widgets for specialization.

### 4.3 Element Lifecycle

```
mount(parent, slot) → [active] ⇄ update(newWidget)
                          │ deactivate()  (removed; may be reinserted same frame via GlobalKey)
                          ▼ unmount()     (end of frame; state disposed)
```

Subclasses: `ComponentElement` (Stateless/Stateful/Inherited/Proxy), `RenderObjectElement` (`Leaf…`, `SingleChild…`, `MultiChild…`).

`BuildContext` is the `Element` exposed via a protocol (`dependOnInheritedWidget`, `findAncestor…`, `size`, `mounted`).

### 4.4 Reconciliation (`updateChild`)

```
updateChild(child: Element?, newWidget: Widget?, slot) -> Element?
  newWidget == nil            → deactivate(child); return nil
  child == nil                → return inflate(newWidget, slot)
  child.widget identical      → (if slot changed, updateSlot); return child
  canUpdate(child.widget,new) → child.update(newWidget); return child
  else                        → deactivate(child); return inflate(newWidget, slot)
```

`updateChildren` (multi-child): sync prefix, sync suffix, keyed map for the middle; unmatched old children are deactivated.

### 4.5 Build Phase & Dirty Tracking

`BuildOwner`:
- `dirtyElements` sorted by depth; `scheduleBuild(for:)` adds and requests a frame.
- `buildScope()` rebuilds parents before children, so a child rebuilt by its parent is not rebuilt twice.
- `finalizeTree()` unmounts inactive elements.
- `InheritedElement` keeps a dependents set; if `updateShouldNotify` is true → only dependents are marked dirty.

### 4.6 State Management & Reactivity

- Primitives: `@State`/`@Binding`, `InheritedWidget`, `ValueNotifier` + `ListenableBuilder`.
- Swift-native: `@Observable` (Swift Observation, cross-platform) via an `ObservationBuilder` widget that uses `withObservationTracking` during build and marks the element dirty on change (`@Observed`).
- All framework state is `@MainActor` ("UI thread").

### 4.7 Stateful Widgets via Property Wrappers

Decision: state lives in property wrappers on a struct widget, not in a `State` class.

```swift
struct CounterPage: ComponentWidget {
    @State var count = 0                       // persisted by the Element
    @Environment(\.theme) var theme            // InheritedWidget lookup
    @Observed var model = CounterModel()       // @Observable class, created once

    func build(context: BuildContext) -> any Widget {
        Column {
            Text("Count: \(count)")
            Button("Increment") { count += 1 }  // mutation marks the element dirty
            Stepper(value: $count)              // $count is Binding<Int>
        }
    }
    func initState(context: BuildContext) { /* once, after first mount */ }
    func dispose() { /* once, on unmount */ }
}
```

**Problem:** widgets are recreated on every build, so stored values in the struct cannot persist.

**Mechanism:**
```swift
public protocol DynamicProperty { var _slot: AnyStateBox { get } }

@MainActor public final class StateBox<V> {
    var value: V
    var forward: StateBox<V>?                  // set on update → persistent box
    weak var element: ComponentElement?        // set at mount
    func get() -> V { (forward ?? self).value }
    func set(_ v: V) { let t = forward ?? self; t.value = v; t.element?.markNeedsBuild() }
}
@propertyWrapper @MainActor
public struct State<V>: DynamicProperty {
    let box: StateBox<V>                       // created in init with the initial value
    public init(wrappedValue: V) { box = StateBox(value: wrappedValue) }
    public var wrappedValue: V { get { box.get() } nonmutating set { box.set(newValue) } }
    public var projectedValue: Binding<V> { Binding(get: box.get, set: box.set) }
}
```

- **Mount:** element discovers the widget's `DynamicProperty` members (macro-generated list; `Mirror` fallback), keeps their boxes as its persistent `slots`, sets `box.element = self`, then calls `initState`.
- **Update (parent rebuilt):** the new widget instance has fresh boxes holding initial values. The element sets `newBox.forward = persistentBox` for each slot (matched by declaration order), then rebuilds. Closures captured from any build read/write the persistent value.
- **Set:** writes to the persistent box; if the value changed, `markNeedsBuild()`. Multiple writes in one frame coalesce into one rebuild (dirty flag in `BuildOwner`).
- **Identity:** state lifetime = element lifetime (same type + key + position, §4.4). Change the `key` to reset state.
- **Other wrappers:** `@Binding` (two-way reference), `@Observed` (`@Observable` model owned by the element, via `withObservationTracking`), `@Environment` (inherited lookup, registers dependency), `@FocusState` (later).
- **Replacing `State` hooks:** `initState`→`initState(context:)`, `dispose`→`dispose()`, `didUpdateWidget`→`.onChange(of:)` modifier.

| Aspect | Property wrappers (chosen) | `State` class |
|---|---|---|
| Boilerplate | Low (one struct) | Two types + `createState` |
| Swift idiom / macro-friendly | High | Low |
| Lifecycle control | Via hooks/modifiers | Full override |
| Per-rebuild cost | Box alloc + forwarding (mitigate with macro, no `Mirror`) | None |
| `GlobalKey.currentState` access | Not available; use `@Binding`/model/controller | Yes |
| Thread safety | `@MainActor` | `@MainActor` |

## 5. Render Tree, Layout, Paint

### 5.1 RenderObject

```swift
@MainActor
open class RenderObject {
    var parent: RenderObject?
    var parentData: ParentData?
    var owner: PipelineOwner?
    var needsLayout = true, needsPaint = true, needsCompositingBitsUpdate = true
    open func performLayout()
    open func paint(_ ctx: PaintingContext, _ offset: Offset)
    open func hitTest(_ result: inout HitTestResult, position: Offset) -> Bool
    open var sizedByParent: Bool { false }
    open var isRepaintBoundary: Bool { false }
    func markNeedsLayout(); func markNeedsPaint()
}
open class RenderBox: RenderObject { var size: Size; var constraints: BoxConstraints }
```

`RenderBox` (cartesian) and `RenderSliver` (scrolling). Flutter mixins map to protocols with default implementations / generic bases: `RenderObjectWithChild<C>`, `ContainerRenderObject<C, PD>`.

### 5.2 Layout — "Constraints go down, sizes go up, parent sets position"

```
parent.performLayout():
   child.layout(constraints, parentUsesSize: true)
   child.parentData.offset = …
   size = constraints.constrain(…)
```

- `BoxConstraints(minW,maxW,minH,maxH)` with tight/loose/unbounded semantics.
- Relayout boundary if `!parentUsesSize || sizedByParent || constraints.isTight || parent == nil`. `markNeedsLayout` bubbles only to the nearest boundary.
- Intrinsic sizing and baselines are opt-in (expensive).

### 5.3 PipelineOwner

Sets: `nodesNeedingLayout`, `…CompositingBitsUpdate`, `…Paint`, `…Semantics`. Per frame, in order:

1. `flushLayout()` (shallow first)
2. `flushCompositingBits()`
3. `flushPaint()` (deep first)
4. `flushSemantics()`

### 5.4 Paint & Layer Tree

- `PaintingContext` wraps a `PictureRecorder` + `Canvas` + current `ContainerLayer`.
- Repaint boundaries own an `OffsetLayer`; unchanged subtrees reuse cached layer/picture.
- Layers: `OffsetLayer`, `TransformLayer`, `ClipRectLayer`, `ClipRRectLayer`, `ClipPathLayer`, `OpacityLayer`, `ColorFilterLayer`, `ImageFilterLayer`, `BackdropFilterLayer`, `PictureLayer`, `TextureLayer`, `PlatformViewLayer` (future).
- Frame output: `Scene` = layer tree root + pixel ratio + size.

### 5.5 Canvas API (record, don't draw)

```swift
public protocol Canvas {
    func save(); func restore(); func saveLayer(_ bounds: Rect?, _ paint: Paint)
    func translate(_ dx: Double, _ dy: Double); func scale/rotate/transform(_ m: Matrix4)
    func clipRect/clipRRect/clipPath(_ …, antiAlias: Bool)
    func drawRect/drawRRect/drawCircle/drawPath/drawLine/drawPoints
    func drawImage(_ image: Image, at: Offset, paint: Paint)
    func drawParagraph(_ p: Paragraph, at: Offset)
    func drawShadow(...); func drawVertices(...); func drawAtlas(...)
}
```

`PictureRecorder.canvas` appends to an immutable `Sendable` **DisplayList** (compact command buffer, no GPU objects). This is the decoupling point between the UI thread and any renderer.

## 6. Frame Pipeline & Scheduling

```
VSync (from PlatformHost)
  └▶ Scheduler.handleBeginFrame(timestamp)
       1. (Reserved: animation tickers — deferred)
       2. Microtasks / async continuations
       3. handleDrawFrame:
            BuildOwner.buildScope()
            PipelineOwner.flushLayout → CompositingBits → Paint → Semantics
            compositeFrame() → Scene
       4. Post-frame callbacks
  └▶ submit(Scene) ──▶ Raster Thread ──▶ RenderBackend ──▶ present
```

- Demand-driven: no dirty work ⇒ no frame (idle = 0 CPU).
- Threads: **UI** (main actor: build/layout/paint-record), **Raster** (Scene → GPU; owns GPU context), **IO** (image decode, assets, shader warm-up). Scene handoff uses immutable `Sendable` data and a bounded pipeline (depth 2).
- `FrameTiming` hooks for tooling.

## 7. Rendering Backend Abstraction

```swift
public protocol RenderBackend: Sendable {
    func makeSurface(for target: NativeSurfaceDescriptor, size: PixelSize, scale: Double) throws -> RenderSurface
    var capabilities: BackendCapabilities { get }
}
public protocol RenderSurface {
    func resize(_ size: PixelSize, scale: Double)
    func render(_ scene: Scene) throws -> FrameResult   // raster thread
    func readPixels() -> Image?                          // golden tests
}
public protocol ImageFactory { func decode(_ data: [UInt8]) async throws -> Image }
```

`NativeSurfaceDescriptor` enum: `.metalLayer`, `.hwnd`, `.waylandSurface`, `.x11Window`, `.androidNativeWindow`, `.canvasElement`, `.offscreen` — the renderer knows only a handle, not the OS.

`Compositor` (raster thread) walks the layer tree applying transforms/clips/opacity and replays each `DisplayList` into the backend canvas. Unchanged repaint-boundary layers are cached as backend textures.

## 8. Backend Plan

| Backend | Role | Notes |
|---|---|---|
| **Skia (primary)** | All platforms | C API (`sk_*`) or thin C shim over C++ (Swift C++ interop). Start with Ganesh (GL/Metal/Vulkan/D3D); migrate to Graphite when stable. DisplayList → `SkCanvas` ~1:1. Provides paths, SkParagraph text, filters, codecs. |
| **Metal (direct)** | Apple fast path, later | Own renderer (tessellation + SDF/instancing). High effort; only if Skia bottlenecks. |
| **Impeller** | Optional spike | C++ engine tied to Flutter's display list/aiks; extraction is non-trivial. Adapt DisplayList → aiks as research. |
| **Software** | Fallback + CI | Skia CPU raster or small Swift rasterizer; used for goldens/headless. |

Recommendation: v1 on Skia only; keep `RenderBackend` stable so Metal/Impeller are additive. Mitigate Skia build pain with prebuilt per-platform artifacts via SwiftPM binary targets.

## 9. Platform Abstraction (Embedders)

```swift
@MainActor
public protocol PlatformHost {
    func createWindow(_ cfg: WindowConfig) -> PlatformWindow
    var vsync: VsyncSource { get }
    var inputEvents: AsyncStream<PlatformEvent> { get }   // pointer, key, scroll, touch, IME
    var textInput: TextInputClient { get }
    var clipboard: Clipboard { get }
    var accessibility: AccessibilityBridge { get }
    var runLoop: RunLoopIntegration { get }                // post to UI thread, timers
    var systemInfo: SystemInfo { get }                     // DPI, dark mode, locale, safe areas
}
```

| Platform | Window/Surface | Vsync | Swift availability |
|---|---|---|---|
| macOS | NSWindow + CAMetalLayer | CVDisplayLink | Native |
| iOS *(deferred)* | UIView + CAMetalLayer | CADisplayLink | Native |
| Windows | Win32 HWND; D3D12/Vulkan/GL | DWM / DXGI vblank | Swift on Windows |
| Linux | Wayland (xdg-shell) / X11 | frame callback / Present | Swift on Linux |
| Android *(deferred)* | GameActivity + ANativeWindow | Choreographer | Swift Android SDK |
| Web *(deferred)* | `<canvas>` + WebGL/WebGPU | requestAnimationFrame | SwiftWasm (JavaScriptKit) |

Core never calls OS APIs; use `FoundationEssentials` + `swift-system`. OS-specific code lives only in `AdigaEmbedder*`.

## 10. Input, Hit Testing, Gestures

- Embedder converts OS events → `PointerEvent` (device kind, logical-point position, pressure, buttons, timestamp). Positions are logical points: the embedder divides device pixels by the device pixel ratio, so hit tests and layout share one coordinate space on scaled displays.
- `GestureBinding` hit-tests from the root `RenderView`; each `RenderObject.hitTest` appends `HitTestEntry`s with transforms; dispatch goes leaf→root.
- **Gesture Arena**: recognizers (`Tap`, `DoubleTap`, `LongPress`, `Pan`, `Drag`, `Scale`) join an arena per pointer; winner = first to accept / last remaining / sweep on pointer-up. Widgets: `GestureDetector`, `Listener`, `MouseRegion`, `Focus`.
- Keyboard: `FocusManager` + `FocusScope`, `Shortcuts`/`Actions`. Text input via `TextInputClient` (IME composition per platform).

## 11. Animation — OUT OF SCOPE (deferred)

Not part of v1. The scheduler keeps a reserved transient-callback phase so animation can be added later without changing the frame pipeline. Parked design notes:

- `Ticker` (vsync-driven), `AnimationController: Animation<Double>`, `CurvedAnimation`, `Tween<T: Lerpable>`, `AnimatedBuilder`, implicit widgets (`AnimatedContainer`, `AnimatedOpacity`), spring/clamping simulations.
- `Lerpable` protocol (Color, Offset, Size, Rect, EdgeInsets, Matrix4).
- Optional async API: `for await t in controller.values`.

## 12. Text & Fonts

- `Paragraph` from a `TextSpan` tree; line breaking, bidi, shaping via HarfBuzz + ICU (or SkParagraph) behind a `TextLayoutEngine` protocol.
- Fonts: bundled assets, per-platform `FontProvider` for system fonts, per-script fallback chain.
- `RenderParagraph` → size + caret/selection geometry; `EditableText` builds on it.

## 13. Scrolling & Lists

- Sliver protocol (`SliverConstraints` → `SliverGeometry`), `Viewport`, `ScrollController`, `ScrollPosition`, `ScrollPhysics` (clamping only in v1; no fling/spring until animation lands).
- Lazy children via `SliverChildDelegate` (build/destroy on demand, keep-alive).

## 14. Accessibility

- `SemanticsNode` tree built in the semantics phase from each RenderObject's semantics configuration.
- `AccessibilityBridge` → NSAccessibility / UIAccessibility / UIA / AT-SPI / Android AccessibilityNodeInfo / ARIA overlay (Web).

## 15. Swift Developer Experience

### 15.1 DSL

```swift
struct CounterPage: ComponentWidget {
    @State var count = 0
    func build(context: BuildContext) -> any Widget {
        Center {
            Column(mainAxisAlignment: .center) {
                Text("Count: \(count)").style(.headline)
                Button("Increment") { count += 1 }
                    .padding(.all(12))
            }
        }
    }
}

@main struct DemoApp: AdigaApp {
    var body: some Widget { MaterialApp(home: CounterPage()) }
}
```

- `@WidgetBuilder` supports `if/else`, `for`, `switch`.
- Modifiers (`.padding`, `.expanded`, `.background`) are extensions returning wrapper widgets, keeping the tree Flutter-shaped.
- Optional macro to synthesize `createElement`/`key` boilerplate.

### 15.2 Concurrency

- Framework objects `@MainActor`; async work via `Task { await …; count = result }` (a `@State` write). `Scene`, `DisplayList`, `Image` are `Sendable`.
- Embedder supplies the main-actor executor hook so `Task` continuations run on the UI run loop on non-Apple platforms.

### 15.3 Hot reload (hard in Swift — phased)

1. v1: fast incremental rebuild + restart with state snapshot (`Restorable` protocol).
2. v2: dylib hot-swap of `build` methods on desktop (`adiga run --hot`).
3. Web: module reload.

### 15.4 Tooling

- `adiga create | run -d <device> | build <target> | test | doctor`.
- Inspector over local WebSocket: widget/element/render trees, repaint rainbow, layout bounds, frame timeline.

## 16. Testing

- `HeadlessHost` + Software backend; deterministic frames with a fake clock.
- `WidgetTester`: `pumpWidget`, `tap(find:)`, `pump(duration:)`, `find.byType/byKey/text`.
- Goldens: PNG from `readPixels()`, tolerance diff.
- Unit tests: constraint math, key-move reconciliation.

## 17. Performance Strategies

- Value-type widgets; keep geometry as structs; avoid per-frame heap allocation in layout/paint.
- Reuse RenderObjects; short-circuit identical widgets (`Equatable` fast path).
- Auto repaint boundaries for scrollables.
- Shader/pipeline warm-up at startup.
- Cut ARC traffic with `unowned(unsafe)`/`Unmanaged` parent pointers (profile-driven); `final`/`@inline(__always)` judiciously.

## 18. Roadmap (durations = assumption A6)

| Milestone | Scope | Exit criterion |
|---|---|---|
| M0 (2–3 mo) | Foundation, geometry, DisplayList, Software backend, headless host | Coloured rects → PNG in CI |
| M1 (3 mo) | Widget/Element core, BuildOwner, RenderBox layout (Flex, Stack, Padding, SizedBox), Skia on macOS | Counter app at 60 fps |
| M2 (3 mo) | Text, gestures, focus, ScrollView/ListView | Todo app; golden suite |
| M3 (3–4 mo) | Windows + Linux embedders, IME, macOS a11y | Same app on 3 desktops |
| M4 (3 mo) | `AdigaMaterial`/`AdigaCupertino` as separate packages, inspector, hot reload v2 | Desktop sample apps |
| M5 (3 mo) | Metal/Impeller spikes, perf hardening, packaging/installers | Public desktop beta |
| Later | iOS, Android, Web embedders | Out of v1 scope |

## 19. Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Swift toolchain maturity on Windows/Linux | High | Pure-Swift core, minimal deps; CI matrix from M0 |
| Skia build/distribution complexity | High | Prebuilt binary targets; pin Skia milestone; thin C shim |
| ARC overhead in tree traversal | Medium | Profile; unmanaged refs; arenas |
| Text shaping/IME per platform | High | Isolate behind `TextLayoutEngine`/`TextInputClient`; reuse HarfBuzz/ICU |
| No Dart-style hot reload | Medium | Phased approach (§15.3) |
| Impeller extraction | Medium | Optional spike |
| Scope (Flutter took years and a large team) | High | Ship narrow M1–M2 vertical slice first |

## 20. Widget Catalogue (planned)

Planned, not implemented. Animated widgets are excluded (animation is out of scope, §11).

| Category | Widgets | Milestone |
|---|---|---|
| Layout | `Center`, `Align`, `Padding`, `SizedBox`, `ConstrainedBox`, `Container`, `Row`, `Column`, `Flex`, `Expanded`, `Flexible`, `Stack`, `Positioned`, `Spacer`, `Wrap`, `AspectRatio`, `FittedBox`, `LayoutBuilder` | M1 |
| Painting | `DecoratedBox`, `ColoredBox`, `ClipRect`, `ClipRRect`, `ClipPath`, `Opacity`, `Transform`, `CustomPaint`, `BackdropFilter`, `Image` | M1–M2 |
| Text | `Text`, `RichText`, `DefaultTextStyle`, `SelectableText`, `TextField` (single/multi-line) | M2 |
| Interaction | `GestureDetector`, `Listener`, `MouseRegion`, `Focus`, `FocusScope`, `Shortcuts`, `Actions` | M2 |
| Scrolling | `ScrollView`, `ListView` (incl. `.builder`), `GridView`, `CustomScrollView` + slivers, `Scrollbar` | M2 |
| Navigation / overlays | `Navigator`, `Overlay`, `Route`; `Window`/`Windows` (pending multi-window decision) | M2–M3 |
| Inherited data / builders | `InheritedWidget`, `Theme`, `MediaQuery` equivalents, `Builder`, `ListenableBuilder`, `ObservationBuilder` | M1 |
| Accessibility | `Semantics`, `ExcludeSemantics` | M3 |
| Design systems (separate packages, M4) | `AdigaMaterial` / `AdigaCupertino`: Button variants, `Checkbox`, `Switch`, `Slider`, `Dropdown`, `Card`, `Dialog`, `AppBar`, `Scaffold`, `Tabs`, menus, tooltips | M4 |

Open gaps: desktop-specific widgets (native menu bar, context menus, file dialogs, drag-and-drop) need embedder support and are unscheduled; platform views (native widget embedding) are a v1 non-goal.

## 21. Decisions (resolved open questions)

1. Material/Cupertino-equivalents ship as **separate packages** (`AdigaMaterial`, `AdigaCupertino`), not in the core repo.
2. Swift and OS minimums: **latest stable versions** at development time (see A7).
3. Licensing accepted: Skia (BSD-3), HarfBuzz (MIT), ICU (Unicode). Formal review still applies (below).
4. **Desktop only** for v1 (macOS, Windows, Linux). Mobile/Web deferred.
5. **Skia milestone per platform:** macOS uses m144 (skia-pack), Windows uses milestone 160 (`windows-shared/`), and Linux uses milestone 161 (`ThirdParty/skia/Linux/`, a local build). The shim's `SK_MILESTONE >= 160` branch covers 160 and 161. Linux is not yet compiled or tested on 161. See [Adiga-Linux-Plan.md](Adiga-Linux-Plan.md) and the open version decision in `docs/licenses/third-party-licences.md`.

Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner (third-party license review for Skia/HarfBuzz/ICU).
