# Adiga — Implementation Plan (v0.1 Draft)

Companion to `Adiga-Design.md`. Scope: desktop only (macOS, Windows, Linux), no animation, single window in v1 (multi-window = optional epic E22).

## Conventions and assumptions

- Every task is 1–4 hours of one engineer's focused work. Task IDs: `E<epic>-S<story>-T<task>`.
- Definition of done per task: code + unit/widget tests + doc comments, merged with CI green on all 3 desktop hosts.
- Hours are estimates (assumption), not validated with a team. Excludes meetings, review latency, rework and holidays; add a contingency of 25–30% (assumption).
- Tasks inside a story are ordered; epic dependencies are listed per epic. Milestones follow Adiga-Design.md §18.
- Swift/OS versions: latest stable at project start (Data unavailable here); pinned in E0-S2.
- Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner (third-party licences: E0-S1-T3, E21).

## Summary

| Epic | Name | Milestone | Stories | Tasks | Hours |
|---|---|---|---|---|---|
| E0 | Project setup, CI & risk spikes | M0 | 3 | 15 | 44 |
| E1 | Foundation module | M0 | 4 | 18 | 46 |
| E2 | Graphics: Paint, Path, DisplayList, Layers | M0 | 5 | 25 | 67 |
| E3 | Software backend, headless host, golden tests | M0 | 3 | 12 | 35 |
| E4 | Framework core: Widget & Element trees | M1 | 5 | 21 | 60 |
| E5 | BuildOwner & state wrappers | M1 | 5 | 19 | 55 |
| E6 | RenderObject, layout & pipeline | M1 | 5 | 24 | 71 |
| E7 | Painting, compositing & hit testing | M1 | 3 | 14 | 41 |
| E8 | Scheduler, binding & raster thread | M1 | 3 | 11 | 32 |
| E9 | Core widgets (layout & painting) | M1 | 3 | 13 | 40 |
| E10 | Skia backend | M1–M3 | 3 | 15 | 55 |
| E11 | macOS embedder | M1–M3 | 1 | 10 | 31 |
| E12 | Text & fonts | M2 | 4 | 24 | 81 |
| E13 | Input, gestures & focus | M2 | 3 | 17 | 53 |
| E14 | Scrolling & lists | M2 | 3 | 14 | 51 |
| E15 | Navigation & overlays | M2 | 1 | 6 | 18 |
| E16 | Windows embedder | M3 | 1 | 10 | 32 |
| E17 | Linux embedder | M3 | 2 | 14 | 48 |
| E18 | Accessibility | M3 | 2 | 11 | 39 |
| E19 | Tooling, CLI, inspector & testing utils | M2–M4 | 4 | 16 | 58 |
| E20 | AdigaMaterial & AdigaCupertino (separate packages) | M4 | 3 | 14 | 49 |
| E21 | Hardening, docs & release | M5 | 3 | 13 | 46 |
| E22 | (Optional, pending decision) Multi-window support | M3–M4 | 1 | 9 | 33 |
| | **Total (excluding optional E22)** | | | **336** | **1052** |

Approx. 26 engineer-weeks at 40 productive hrs/week (before contingency).

## Suggested sequencing

1. M0: E0, E1, E2, E3 — pure-Swift core + software backend; exit: coloured rects → PNG in CI.
2. M1: E4, E5, E6, E7, E8, E9, E10 (CPU/Metal on macOS), E11 — exit: counter app on macOS at 60 fps.
3. M2: E12, E13, E14, E15, E19 (testing utils) — exit: todo app + golden suite.
4. M3: E16, E17, E18, E10 GPU on Win/Linux — exit: same app on 3 desktops.
5. M4: E19 (CLI, inspector, restart), E20, optional E22.
6. M5: E21 — public desktop beta.

Parallelisation: after E4, one engineer can take the render side (E6/E7) while another takes state (E5); embedders (E11/E16/E17) parallelise once E8 and E10 land.

## E0 — Project setup, CI & risk spikes

Milestone: M0 · Depends on: —


**E0-S1 Repo & package skeleton**

| ID | Task | Hrs |
|---|---|---|
| E0-S1-T1 | Create SwiftPM workspace with module targets per §3 | 2 |
| E0-S1-T2 | Add swift-format/lint config and pre-commit hook | 1 |
| E0-S1-T3 | Add LICENSE, NOTICE and third-party license inventory (Skia, HarfBuzz, ICU) | 2 |
| E0-S1-T4 | Write CONTRIBUTING and coding conventions (naming, @MainActor rules) | 2 |
| | *Story total* | *7* |

**E0-S2 CI matrix**

| ID | Task | Hrs |
|---|---|---|
| E0-S2-T1 | CI pipeline for macOS (build + test) | 3 |
| E0-S2-T2 | CI pipeline for Windows (build + test) | 4 |
| E0-S2-T3 | CI pipeline for Linux (build + test) | 3 |
| E0-S2-T4 | Pin latest stable Swift/OS versions; record in Package.swift and CI | 2 |
| E0-S2-T5 | Verify Observation + swift-syntax macros build on all 3 hosts | 4 |
| E0-S2-T6 | Test and coverage reporting | 2 |
| | *Story total* | *18* |

**E0-S3 Spike: Skia build & distribution**

| ID | Task | Hrs |
|---|---|---|
| E0-S3-T1 | Build Skia on macOS (GN/ninja), record flags | 4 |
| E0-S3-T2 | Build Skia on Windows | 4 |
| E0-S3-T3 | Build Skia on Linux | 4 |
| E0-S3-T4 | Package prebuilt Skia as SwiftPM binaryTarget (proof on macOS) | 4 |
| E0-S3-T5 | Decision doc: C shim vs Swift C++ interop | 3 |
| | *Story total* | *19* |

## E1 — Foundation module

Milestone: M0 · Depends on: E0


**E1-S1 Geometry**

| ID | Task | Hrs |
|---|---|---|
| E1-S1-T1 | Offset and Size | 2 |
| E1-S1-T2 | Rect | 3 |
| E1-S1-T3 | RRect and radius types | 3 |
| E1-S1-T4 | EdgeInsets and Alignment | 3 |
| E1-S1-T5 | Matrix4 core ops (multiply, translate, scale, rotate) | 4 |
| E1-S1-T6 | Matrix4 inverse, transformRect, transformPoint | 3 |
| E1-S1-T7 | Geometry unit tests | 3 |
| | *Story total* | *21* |

**E1-S2 Color**

| ID | Task | Hrs |
|---|---|---|
| E1-S2-T1 | Color struct (ARGB, hex, components) | 2 |
| E1-S2-T2 | Color blending and premultiply helpers | 2 |
| E1-S2-T3 | Color tests | 1 |
| | *Story total* | *5* |

**E1-S3 Listenable**

| ID | Task | Hrs |
|---|---|---|
| E1-S3-T1 | Listenable and ChangeNotifier | 3 |
| E1-S3-T2 | ValueNotifier | 2 |
| E1-S3-T3 | Listenable tests | 1 |
| | *Story total* | *6* |

**E1-S4 Diagnostics, clock, threading**

| ID | Task | Hrs |
|---|---|---|
| E1-S4-T1 | DiagnosticsNode and tree dump | 3 |
| E1-S4-T2 | Clock protocol and FakeClock | 2 |
| E1-S4-T3 | Logging facade | 2 |
| E1-S4-T4 | Main-actor executor hook protocol for embedders | 4 |
| E1-S4-T5 | Post-to-main / TaskScheduler abstraction | 3 |
| | *Story total* | *14* |

## E2 — Graphics: Paint, Path, DisplayList, Layers

Milestone: M0 · Depends on: E1


**E2-S1 Paint and styles**

| ID | Task | Hrs |
|---|---|---|
| E2-S1-T1 | Paint struct (blend mode, style, stroke cap/join) | 3 |
| E2-S1-T2 | Gradients (linear, radial, sweep) | 3 |
| E2-S1-T3 | ColorFilter and ImageFilter descriptors | 2 |
| E2-S1-T4 | BoxShadow and Shadow types | 2 |
| | *Story total* | *10* |

**E2-S2 Path**

| ID | Task | Hrs |
|---|---|---|
| E2-S2-T1 | Path commands (move, line, quad, cubic, close) | 3 |
| E2-S2-T2 | Shape builders (rect, rrect, oval, arc) | 3 |
| E2-S2-T3 | Bounds and fill rules | 2 |
| E2-S2-T4 | Path contains/hit test | 3 |
| E2-S2-T5 | Path tests | 2 |
| | *Story total* | *13* |

**E2-S3 DisplayList and Canvas**

| ID | Task | Hrs |
|---|---|---|
| E2-S3-T1 | Command enum and compact encoding | 4 |
| E2-S3-T2 | PictureRecorder | 3 |
| E2-S3-T3 | Recording Canvas implementation | 4 |
| E2-S3-T4 | save/restore/transform/clip stack | 3 |
| E2-S3-T5 | Immutable Sendable Picture with bounds | 2 |
| E2-S3-T6 | DisplayList dump format and tests | 2 |
| | *Story total* | *18* |

**E2-S4 Layer tree and Scene**

| ID | Task | Hrs |
|---|---|---|
| E2-S4-T1 | Layer base and ContainerLayer | 3 |
| E2-S4-T2 | OffsetLayer and TransformLayer | 2 |
| E2-S4-T3 | Clip layers (rect, rrect, path) | 3 |
| E2-S4-T4 | Opacity, ColorFilter, ImageFilter, Backdrop layers | 4 |
| E2-S4-T5 | PictureLayer | 2 |
| E2-S4-T6 | Scene and SceneBuilder | 3 |
| E2-S4-T7 | Layer tree tests | 2 |
| | *Story total* | *19* |

**E2-S5 Images**

| ID | Task | Hrs |
|---|---|---|
| E2-S5-T1 | Image handle protocol | 2 |
| E2-S5-T2 | ImageFactory decode interface | 2 |
| E2-S5-T3 | ImageCache | 3 |
| | *Story total* | *7* |

## E3 — Software backend, headless host, golden tests

Milestone: M0 · Depends on: E2


**E3-S1 Backend protocols and software rasterizer**

| ID | Task | Hrs |
|---|---|---|
| E3-S1-T1 | RenderBackend, RenderSurface, NativeSurfaceDescriptor protocols | 2 |
| E3-S1-T2 | Bitmap buffer and PNG encoder | 3 |
| E3-S1-T3 | Fill rect/rrect | 4 |
| E3-S1-T4 | Transforms and clips in rasterizer | 4 |
| E3-S1-T5 | Opacity/saveLayer compositing | 3 |
| E3-S1-T6 | Compositor: walk layer tree, replay DisplayList | 4 |
| | *Story total* | *20* |

**E3-S2 Headless host**

| ID | Task | Hrs |
|---|---|---|
| E3-S2-T1 | HeadlessHost implementing PlatformHost | 3 |
| E3-S2-T2 | Fake-clock vsync driver | 2 |
| E3-S2-T3 | Event injection API | 3 |
| | *Story total* | *8* |

**E3-S3 Golden test infrastructure**

| ID | Task | Hrs |
|---|---|---|
| E3-S3-T1 | Golden image comparison with tolerance | 3 |
| E3-S3-T2 | Update-goldens flag | 2 |
| E3-S3-T3 | CI upload of golden diffs | 2 |
| | *Story total* | *7* |

## E4 — Framework core: Widget & Element trees

Milestone: M1 · Depends on: E1, E3


**E4-S1 Keys and widget protocols**

| ID | Task | Hrs |
|---|---|---|
| E4-S1-T1 | Key, ValueKey, UniqueKey | 2 |
| E4-S1-T2 | GlobalKey registry | 4 |
| E4-S1-T3 | Widget, ComponentWidget, RenderObjectWidget, InheritedWidget protocols | 3 |
| E4-S1-T4 | canUpdate (type + key) | 1 |
| | *Story total* | *10* |

**E4-S2 Element base**

| ID | Task | Hrs |
|---|---|---|
| E4-S2-T1 | Element lifecycle (mount/update/deactivate/unmount) | 4 |
| E4-S2-T2 | BuildContext protocol | 2 |
| E4-S2-T3 | Ancestor lookup and visitChildren | 3 |
| E4-S2-T4 | Slot management | 3 |
| E4-S2-T5 | Inactive element list and GlobalKey reinsertion | 3 |
| | *Story total* | *15* |

**E4-S3 ComponentElement and inherited**

| ID | Task | Hrs |
|---|---|---|
| E4-S3-T1 | ComponentElement build/rebuild | 3 |
| E4-S3-T2 | InheritedElement with dependents | 4 |
| E4-S3-T3 | ProxyElement | 2 |
| | *Story total* | *9* |

**E4-S4 RenderObjectElements**

| ID | Task | Hrs |
|---|---|---|
| E4-S4-T1 | LeafRenderObjectElement | 2 |
| E4-S4-T2 | SingleChildRenderObjectElement | 3 |
| E4-S4-T3 | MultiChild updateChildren: prefix/suffix sync | 4 |
| E4-S4-T4 | MultiChild updateChildren: keyed middle | 4 |
| E4-S4-T5 | Reconciliation tests (moves, inserts, removes) | 4 |
| | *Story total* | *17* |

**E4-S5 WidgetBuilder DSL**

| ID | Task | Hrs |
|---|---|---|
| E4-S5-T1 | Result builder: blocks and optionals | 3 |
| E4-S5-T2 | Result builder: either, arrays, for-loops | 2 |
| E4-S5-T3 | Modifier extension pattern (.padding etc.) | 2 |
| E4-S5-T4 | DSL tests | 2 |
| | *Story total* | *9* |

## E5 — BuildOwner & state wrappers

Milestone: M1 · Depends on: E4


**E5-S1 BuildOwner**

| ID | Task | Hrs |
|---|---|---|
| E5-S1-T1 | Depth-sorted dirty list and scheduleBuild | 3 |
| E5-S1-T2 | buildScope | 3 |
| E5-S1-T3 | finalizeTree | 2 |
| E5-S1-T4 | Debug assertions (build during build, etc.) | 2 |
| | *Story total* | *10* |

**E5-S2 @State and @Binding**

| ID | Task | Hrs |
|---|---|---|
| E5-S2-T1 | StateBox and @State wrapper | 4 |
| E5-S2-T2 | DynamicProperty discovery via Mirror | 3 |
| E5-S2-T3 | Forwarding boxes on element update | 3 |
| E5-S2-T4 | Binding and projectedValue | 3 |
| E5-S2-T5 | initState/dispose hooks | 2 |
| E5-S2-T6 | State wrapper tests (persistence, key reset) | 3 |
| | *Story total* | *18* |

**E5-S3 @Observed**

| ID | Task | Hrs |
|---|---|---|
| E5-S3-T1 | @Observed wrapper using withObservationTracking | 4 |
| E5-S3-T2 | ObservationBuilder widget | 3 |
| E5-S3-T3 | Observation tests | 2 |
| | *Story total* | *9* |

**E5-S4 @Environment**

| ID | Task | Hrs |
|---|---|---|
| E5-S4-T1 | EnvironmentValues and key types | 4 |
| E5-S4-T2 | @Environment wrapper backed by InheritedWidget | 2 |
| E5-S4-T3 | Environment tests | 2 |
| | *Story total* | *8* |

**E5-S5 @Widget macro (stretch)**

| ID | Task | Hrs |
|---|---|---|
| E5-S5-T1 | swift-syntax macro package setup | 3 |
| E5-S5-T2 | Generate DynamicProperty list | 4 |
| E5-S5-T3 | Macro tests and Mirror-fallback parity | 3 |
| | *Story total* | *10* |

## E6 — RenderObject, layout & pipeline

Milestone: M1 · Depends on: E2, E4


**E6-S1 RenderObject base**

| ID | Task | Hrs |
|---|---|---|
| E6-S1-T1 | Tree structure (adopt/drop child, parent) | 3 |
| E6-S1-T2 | ParentData | 1 |
| E6-S1-T3 | Owner attach/detach | 2 |
| E6-S1-T4 | markNeedsLayout/markNeedsPaint | 3 |
| | *Story total* | *9* |

**E6-S2 BoxConstraints and RenderBox**

| ID | Task | Hrs |
|---|---|---|
| E6-S2-T1 | BoxConstraints API | 3 |
| E6-S2-T2 | RenderBox size and layout() | 4 |
| E6-S2-T3 | Relayout boundary logic | 4 |
| E6-S2-T4 | Intrinsic sizes (opt-in) | 3 |
| | *Story total* | *14* |

**E6-S3 PipelineOwner**

| ID | Task | Hrs |
|---|---|---|
| E6-S3-T1 | Node sets and flushLayout | 3 |
| E6-S3-T2 | flushCompositingBits | 3 |
| E6-S3-T3 | flushPaint | 3 |
| E6-S3-T4 | flushSemantics stub | 1 |
| | *Story total* | *10* |

**E6-S4 Layout render objects**

| ID | Task | Hrs |
|---|---|---|
| E6-S4-T1 | RenderPadding | 2 |
| E6-S4-T2 | RenderConstrainedBox / SizedBox | 2 |
| E6-S4-T3 | RenderPositionedBox (Align/Center) | 3 |
| E6-S4-T4 | RenderFlex: flex distribution | 4 |
| E6-S4-T5 | RenderFlex: cross-axis, alignment, overflow | 4 |
| E6-S4-T6 | RenderStack and positioned children | 4 |
| E6-S4-T7 | RenderWrap | 4 |
| E6-S4-T8 | RenderAspectRatio | 2 |
| E6-S4-T9 | RenderFittedBox | 3 |
| E6-S4-T10 | LayoutBuilder render + element | 4 |
| | *Story total* | *32* |

**E6-S5 Root**

| ID | Task | Hrs |
|---|---|---|
| E6-S5-T1 | RenderView and configuration | 3 |
| E6-S5-T2 | RootWidget and runApp wiring | 3 |
| | *Story total* | *6* |

## E7 — Painting, compositing & hit testing

Milestone: M1 · Depends on: E6


**E7-S1 PaintingContext**

| ID | Task | Hrs |
|---|---|---|
| E7-S1-T1 | Recorder + canvas management | 3 |
| E7-S1-T2 | pushLayer helpers (clip/opacity/transform) | 3 |
| E7-S1-T3 | Repaint boundary layer reuse | 4 |
| | *Story total* | *10* |

**E7-S2 Painting render objects**

| ID | Task | Hrs |
|---|---|---|
| E7-S2-T1 | RenderDecoratedBox + BoxDecoration (color, border) | 4 |
| E7-S2-T2 | Border radius, box shadow, gradient decoration | 4 |
| E7-S2-T3 | RenderClipRect/RRect/Path | 3 |
| E7-S2-T4 | RenderOpacity | 2 |
| E7-S2-T5 | RenderTransform | 3 |
| E7-S2-T6 | RenderCustomPaint | 2 |
| E7-S2-T7 | RenderBackdropFilter | 2 |
| E7-S2-T8 | RenderImage | 3 |
| | *Story total* | *23* |

**E7-S3 Hit testing**

| ID | Task | Hrs |
|---|---|---|
| E7-S3-T1 | HitTestResult and HitTestEntry | 3 |
| E7-S3-T2 | RenderBox.hitTest with transforms | 3 |
| E7-S3-T3 | Hit test tests | 2 |
| | *Story total* | *8* |

## E8 — Scheduler, binding & raster thread

Milestone: M1 · Depends on: E5, E6, E7


**E8-S1 Scheduler**

| ID | Task | Hrs |
|---|---|---|
| E8-S1-T1 | Frame phases and callbacks | 3 |
| E8-S1-T2 | Demand-driven frame requests | 3 |
| E8-S1-T3 | Post-frame callbacks | 2 |
| E8-S1-T4 | Reserved transient-callback phase (animation placeholder) | 1 |
| | *Story total* | *9* |

**E8-S2 Binding**

| ID | Task | Hrs |
|---|---|---|
| E8-S2-T1 | AdigaBinding wiring Build/Pipeline/Scheduler | 4 |
| E8-S2-T2 | runApp and root attachment | 3 |
| E8-S2-T3 | drawFrame sequence and compositeFrame | 3 |
| | *Story total* | *10* |

**E8-S3 Raster thread**

| ID | Task | Hrs |
|---|---|---|
| E8-S3-T1 | Raster thread with bounded queue (depth 2) | 4 |
| E8-S3-T2 | Sendable Scene handoff | 3 |
| E8-S3-T3 | FrameTiming collection | 3 |
| E8-S3-T4 | Resize and DPI change handling | 3 |
| | *Story total* | *13* |

## E9 — Core widgets (layout & painting)

Milestone: M1 · Depends on: E5, E6, E7


**E9-S1 Layout widgets**

| ID | Task | Hrs |
|---|---|---|
| E9-S1-T1 | Padding, SizedBox, ConstrainedBox, Container | 3 |
| E9-S1-T2 | Center, Align | 2 |
| E9-S1-T3 | Row, Column, Flex, Expanded, Flexible, Spacer | 4 |
| E9-S1-T4 | Stack, Positioned | 3 |
| E9-S1-T5 | Wrap, AspectRatio, FittedBox | 3 |
| E9-S1-T6 | Layout widget tests (widget tester + goldens) | 4 |
| | *Story total* | *19* |

**E9-S2 Painting widgets**

| ID | Task | Hrs |
|---|---|---|
| E9-S2-T1 | DecoratedBox, ColoredBox | 2 |
| E9-S2-T2 | ClipRect/ClipRRect/ClipPath, Opacity, Transform | 4 |
| E9-S2-T3 | CustomPaint, Image, BackdropFilter | 3 |
| E9-S2-T4 | Painting widget goldens | 3 |
| | *Story total* | *12* |

**E9-S3 Builders and inherited data**

| ID | Task | Hrs |
|---|---|---|
| E9-S3-T1 | Builder, LayoutBuilder, ListenableBuilder | 3 |
| E9-S3-T2 | Theme and MediaQuery equivalents | 4 |
| E9-S3-T3 | DefaultTextStyle (needs E12) | 2 |
| | *Story total* | *9* |

## E10 — Skia backend

Milestone: M1–M3 · Depends on: E3, E8, E0 spike


**E10-S1 Skia binding**

| ID | Task | Hrs |
|---|---|---|
| E10-S1-T1 | C shim / interop target build | 4 |
| E10-S1-T2 | CPU raster surface (replaces interim rasterizer) | 3 |
| E10-S1-T3 | Replay DisplayList: shapes and transforms | 4 |
| E10-S1-T4 | Replay DisplayList: paths, paints, clips | 4 |
| E10-S1-T5 | saveLayer, opacity and image filters | 3 |
| E10-S1-T6 | Image codecs and Image bridge | 4 |
| E10-S1-T7 | Gradients, shaders, shadows | 3 |
| | *Story total* | *25* |

**E10-S2 GPU surfaces**

| ID | Task | Hrs |
|---|---|---|
| E10-S2-T1 | Metal surface (macOS) | 4 |
| E10-S2-T2 | Vulkan/GL surface (Linux) | 4 |
| E10-S2-T3 | D3D12 or Vulkan surface (Windows) | 4 |
| E10-S2-T4 | Context lifecycle, resize, present | 4 |
| E10-S2-T5 | Retained layer raster cache | 4 |
| E10-S2-T6 | Shader/pipeline warm-up | 3 |
| | *Story total* | *23* |

**E10-S3 Performance**

| ID | Task | Hrs |
|---|---|---|
| E10-S3-T1 | Benchmark scenes (lists, text, blur, clips) | 3 |
| E10-S3-T2 | Profile and tune hot paths | 4 |
| | *Story total* | *7* |

## E11 — macOS embedder

Milestone: M1–M3 · Depends on: E8, E10


**E11-S1 macOS host**

| ID | Task | Hrs |
|---|---|---|
| E11-S1-T1 | NSApplication run loop and main-actor executor | 4 |
| E11-S1-T2 | NSWindow creation and config | 3 |
| E11-S1-T3 | CAMetalLayer host view | 3 |
| E11-S1-T4 | CVDisplayLink vsync | 3 |
| E11-S1-T5 | Pointer and scroll event mapping | 4 |
| E11-S1-T6 | Keyboard event mapping | 3 |
| E11-S1-T7 | DPI, dark mode, system info | 2 |
| E11-S1-T8 | Clipboard and cursor shapes | 3 |
| E11-S1-T9 | Resize and live-resize handling | 3 |
| E11-S1-T10 | App lifecycle and basic menu bar | 3 |
| | *Story total* | *31* |

## E12 — Text & fonts

Milestone: M2 · Depends on: E7, E10


**E12-S1 Text model**

| ID | Task | Hrs |
|---|---|---|
| E12-S1-T1 | TextStyle and TextSpan | 3 |
| E12-S1-T2 | TextAlign, overflow, direction types | 2 |
| E12-S1-T3 | TextLayoutEngine protocol and Paragraph API | 3 |
| | *Story total* | *8* |

**E12-S2 Layout engine**

| ID | Task | Hrs |
|---|---|---|
| E12-S2-T1 | Integrate HarfBuzz/ICU (or SkParagraph shim) | 4 |
| E12-S2-T2 | Line breaking and bidi | 4 |
| E12-S2-T3 | Metrics and glyph position hit-testing | 4 |
| E12-S2-T4 | Font manager and asset fonts | 4 |
| E12-S2-T5 | System fonts: macOS | 3 |
| E12-S2-T6 | System fonts: Windows (DirectWrite) | 3 |
| E12-S2-T7 | System fonts: Linux (fontconfig) | 3 |
| E12-S2-T8 | Fallback chain | 3 |
| | *Story total* | *28* |

**E12-S3 Text widgets**

| ID | Task | Hrs |
|---|---|---|
| E12-S3-T1 | RenderParagraph | 4 |
| E12-S3-T2 | Text and RichText widgets | 3 |
| E12-S3-T3 | SelectableText: selection model | 4 |
| E12-S3-T4 | SelectableText: handles, copy, painting | 4 |
| | *Story total* | *15* |

**E12-S4 Editing**

| ID | Task | Hrs |
|---|---|---|
| E12-S4-T1 | EditableText render object | 4 |
| E12-S4-T2 | Caret and selection painting | 3 |
| E12-S4-T3 | TextEditingController | 3 |
| E12-S4-T4 | TextInputClient protocol | 2 |
| E12-S4-T5 | macOS IME bridge (NSTextInputClient) | 4 |
| E12-S4-T6 | Editing shortcuts (cut/copy/paste/select all) | 3 |
| E12-S4-T7 | TextField widget (single-line) | 4 |
| E12-S4-T8 | Multi-line TextField | 4 |
| E12-S4-T9 | Undo/redo | 3 |
| | *Story total* | *30* |

## E13 — Input, gestures & focus

Milestone: M2 · Depends on: E7, E11


**E13-S1 Pointer pipeline**

| ID | Task | Hrs |
|---|---|---|
| E13-S1-T1 | PointerEvent model | 2 |
| E13-S1-T2 | Pixel→logical converter | 2 |
| E13-S1-T3 | GestureBinding dispatch | 4 |
| E13-S1-T4 | MouseRegion with enter/exit/hover | 4 |
| E13-S1-T5 | Listener widget | 2 |
| | *Story total* | *14* |

**E13-S2 Gesture arena**

| ID | Task | Hrs |
|---|---|---|
| E13-S2-T1 | GestureArena | 4 |
| E13-S2-T2 | TapGestureRecognizer | 3 |
| E13-S2-T3 | DoubleTapGestureRecognizer | 3 |
| E13-S2-T4 | LongPressGestureRecognizer | 3 |
| E13-S2-T5 | Pan/Drag recognizers | 4 |
| E13-S2-T6 | ScaleGestureRecognizer | 3 |
| E13-S2-T7 | GestureDetector widget | 3 |
| | *Story total* | *23* |

**E13-S3 Focus & shortcuts**

| ID | Task | Hrs |
|---|---|---|
| E13-S3-T1 | FocusNode and FocusScope tree | 4 |
| E13-S3-T2 | Tab traversal | 3 |
| E13-S3-T3 | Focus widget | 2 |
| E13-S3-T4 | Shortcuts and Actions | 4 |
| E13-S3-T5 | Key event routing | 3 |
| | *Story total* | *16* |

## E14 — Scrolling & lists

Milestone: M2 · Depends on: E7, E13


**E14-S1 Sliver core**

| ID | Task | Hrs |
|---|---|---|
| E14-S1-T1 | SliverConstraints and SliverGeometry | 4 |
| E14-S1-T2 | RenderViewport | 4 |
| E14-S1-T3 | RenderSliverList | 4 |
| E14-S1-T4 | RenderSliverGrid | 4 |
| E14-S1-T5 | RenderSliverPadding and ToBoxAdapter | 3 |
| | *Story total* | *19* |

**E14-S2 Scroll mechanics**

| ID | Task | Hrs |
|---|---|---|
| E14-S2-T1 | ScrollPosition and ScrollController | 4 |
| E14-S2-T2 | ScrollPhysics (clamping only) | 2 |
| E14-S2-T3 | Wheel and trackpad input | 3 |
| E14-S2-T4 | Drag scrolling | 3 |
| E14-S2-T5 | Scrollbar widget | 4 |
| | *Story total* | *16* |

**E14-S3 Lazy children & widgets**

| ID | Task | Hrs |
|---|---|---|
| E14-S3-T1 | SliverChildDelegate lazy element creation | 4 |
| E14-S3-T2 | Keep-alive support | 4 |
| E14-S3-T3 | ListView / GridView / CustomScrollView / ScrollView widgets | 4 |
| E14-S3-T4 | Scroll widget tests and goldens | 4 |
| | *Story total* | *16* |

## E15 — Navigation & overlays

Milestone: M2 · Depends on: E9, E13


**E15-S1 Overlay and navigation**

| ID | Task | Hrs |
|---|---|---|
| E15-S1-T1 | Overlay and OverlayEntry | 4 |
| E15-S1-T2 | Navigator stack and Route | 4 |
| E15-S1-T3 | push/pop API | 3 |
| E15-S1-T4 | Modal barrier | 2 |
| E15-S1-T5 | PopupRoute | 2 |
| E15-S1-T6 | Navigation tests | 3 |
| | *Story total* | *18* |

## E16 — Windows embedder

Milestone: M3 · Depends on: E8, E10


**E16-S1 Win32 host**

| ID | Task | Hrs |
|---|---|---|
| E16-S1-T1 | Swift-on-Windows build and Win32 window class | 4 |
| E16-S1-T2 | Message loop and main-actor executor | 4 |
| E16-S1-T3 | HWND render surface | 3 |
| E16-S1-T4 | Vsync (DWM/DXGI) | 3 |
| E16-S1-T5 | Pointer, mouse and keyboard mapping | 4 |
| E16-S1-T6 | Per-monitor DPI awareness | 3 |
| E16-S1-T7 | Clipboard and cursor | 3 |
| E16-S1-T8 | IME (TSF/IMM32) | 4 |
| E16-S1-T9 | Dark mode and system info | 2 |
| E16-S1-T10 | Window lifecycle and resize | 2 |
| | *Story total* | *32* |

## E17 — Linux embedder

Milestone: M3 · Depends on: E8, E10


**E17-S1 Wayland host**

| ID | Task | Hrs |
|---|---|---|
| E17-S1-T1 | Wayland connection and registry | 4 |
| E17-S1-T2 | xdg-shell window | 4 |
| E17-S1-T3 | EGL/Vulkan surface on wl_surface | 4 |
| E17-S1-T4 | Frame-callback vsync | 3 |
| E17-S1-T5 | Seat: pointer input | 4 |
| E17-S1-T6 | Seat: keyboard (xkbcommon) | 3 |
| E17-S1-T7 | Fractional scale and DPI | 3 |
| E17-S1-T8 | Clipboard (data-device) | 3 |
| E17-S1-T9 | Cursor theme | 3 |
| E17-S1-T10 | IME (text-input-v3) | 4 |
| | *Story total* | *35* |

**E17-S2 X11 fallback host**

| ID | Task | Hrs |
|---|---|---|
| E17-S2-T1 | X11 window and surface | 4 |
| E17-S2-T2 | X11 input events | 4 |
| E17-S2-T3 | X11 vsync (Present) | 3 |
| E17-S2-T4 | System info and settings | 2 |
| | *Story total* | *13* |

## E18 — Accessibility

Milestone: M3 · Depends on: E6, E11, E16, E17


**E18-S1 Semantics core**

| ID | Task | Hrs |
|---|---|---|
| E18-S1-T1 | Semantics configuration API | 3 |
| E18-S1-T2 | SemanticsNode tree build | 4 |
| E18-S1-T3 | flushSemantics | 3 |
| E18-S1-T4 | Semantics and ExcludeSemantics widgets | 2 |
| E18-S1-T5 | Semantics tests | 3 |
| | *Story total* | *15* |

**E18-S2 Platform bridges**

| ID | Task | Hrs |
|---|---|---|
| E18-S2-T1 | macOS NSAccessibility: node mapping | 4 |
| E18-S2-T2 | macOS NSAccessibility: actions and focus | 4 |
| E18-S2-T3 | Windows UIA: provider tree | 4 |
| E18-S2-T4 | Windows UIA: actions and focus | 4 |
| E18-S2-T5 | Linux AT-SPI: tree export | 4 |
| E18-S2-T6 | Linux AT-SPI: actions and focus | 4 |
| | *Story total* | *24* |

## E19 — Tooling, CLI, inspector & testing utils

Milestone: M2–M4 · Depends on: E8


**E19-S1 Testing utilities**

| ID | Task | Hrs |
|---|---|---|
| E19-S1-T1 | WidgetTester pumpWidget/pump | 4 |
| E19-S1-T2 | Finders (type, key, text) | 3 |
| E19-S1-T3 | Tap/gesture simulation | 3 |
| | *Story total* | *10* |

**E19-S2 CLI**

| ID | Task | Hrs |
|---|---|---|
| E19-S2-T1 | adiga create scaffold + template project | 4 |
| E19-S2-T2 | adiga run (desktop) | 4 |
| E19-S2-T3 | adiga build packaging | 4 |
| E19-S2-T4 | adiga doctor | 3 |
| E19-S2-T5 | adiga test wrapper | 2 |
| | *Story total* | *17* |

**E19-S3 Inspector**

| ID | Task | Hrs |
|---|---|---|
| E19-S3-T1 | Inspector WebSocket server | 4 |
| E19-S3-T2 | Widget/Element/Render tree serialization | 4 |
| E19-S3-T3 | Inspector UI: tree view | 4 |
| E19-S3-T4 | Inspector UI: property panel | 4 |
| E19-S3-T5 | Debug overlays (repaint rainbow, layout bounds) | 3 |
| | *Story total* | *19* |

**E19-S4 Hot reload / restart**

| ID | Task | Hrs |
|---|---|---|
| E19-S4-T1 | Restorable protocol and state snapshot | 4 |
| E19-S4-T2 | Fast incremental rebuild + restart with state | 4 |
| E19-S4-T3 | Spike: dylib hot-swap of build methods | 4 |
| | *Story total* | *12* |

## E20 — AdigaMaterial & AdigaCupertino (separate packages)

Milestone: M4 · Depends on: E9, E13, E14, E15


**E20-S1 Package setup & theme**

| ID | Task | Hrs |
|---|---|---|
| E20-S1-T1 | Repo and package setup (two packages) | 2 |
| E20-S1-T2 | Theme, ColorScheme, Typography | 4 |
| | *Story total* | *6* |

**E20-S2 Material widgets**

| ID | Task | Hrs |
|---|---|---|
| E20-S2-T1 | Pressed/hover state visuals (no animation) | 3 |
| E20-S2-T2 | Button variants | 4 |
| E20-S2-T3 | Checkbox, Radio, Switch | 4 |
| E20-S2-T4 | Slider | 3 |
| E20-S2-T5 | Dropdown and menus | 4 |
| E20-S2-T6 | Card, Divider, ListTile | 3 |
| E20-S2-T7 | Dialog, Scaffold, AppBar | 4 |
| E20-S2-T8 | Tabs | 3 |
| E20-S2-T9 | Tooltip | 3 |
| E20-S2-T10 | Desktop context menu overlay | 4 |
| | *Story total* | *35* |

**E20-S3 Cupertino widgets**

| ID | Task | Hrs |
|---|---|---|
| E20-S3-T1 | Cupertino Button and Switch | 4 |
| E20-S3-T2 | Cupertino Dialog and navigation bar | 4 |
| | *Story total* | *8* |

## E21 — Hardening, docs & release

Milestone: M5 · Depends on: All


**E21-S1 Quality**

| ID | Task | Hrs |
|---|---|---|
| E21-S1-T1 | Performance benchmark suite and budgets | 4 |
| E21-S1-T2 | Memory leak audit | 4 |
| E21-S1-T3 | Stress tests (large trees, rapid rebuilds) | 3 |
| E21-S1-T4 | Metal/Impeller backend spike | 4 |
| | *Story total* | *15* |

**E21-S2 Docs and samples**

| ID | Task | Hrs |
|---|---|---|
| E21-S2-T1 | DocC API documentation setup | 4 |
| E21-S2-T2 | Getting-started guide | 3 |
| E21-S2-T3 | Todo sample app | 4 |
| E21-S2-T4 | Widget gallery sample app | 4 |
| | *Story total* | *15* |

**E21-S3 Release**

| ID | Task | Hrs |
|---|---|---|
| E21-S3-T1 | macOS installer/notarization pipeline | 4 |
| E21-S3-T2 | Windows installer pipeline | 4 |
| E21-S3-T3 | Linux packaging (AppImage/deb) | 4 |
| E21-S3-T4 | Legal/Compliance third-party license review | 2 |
| E21-S3-T5 | Beta release checklist | 2 |
| | *Story total* | *16* |

## E22 — (Optional, pending decision) Multi-window support

Milestone: M3–M4 · Depends on: E8, E11, E16, E17


**E22-S1 Multi-window**

| ID | Task | Hrs |
|---|---|---|
| E22-S1-T1 | Window/Windows widgets and WindowRegistry | 4 |
| E22-S1-T2 | Per-window RenderView and PipelineOwner | 4 |
| E22-S1-T3 | Scheduler: frames for multiple surfaces | 4 |
| E22-S1-T4 | Window-aware input routing (WindowID) | 3 |
| E22-S1-T5 | macOS multi-window embedder | 4 |
| E22-S1-T6 | Windows multi-window embedder | 4 |
| E22-S1-T7 | Linux multi-window embedder | 4 |
| E22-S1-T8 | Surface lifecycle and cleanup | 3 |
| E22-S1-T9 | Multi-window tests | 3 |
| | *Story total* | *33* |
