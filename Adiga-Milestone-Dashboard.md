# Adiga — Milestone & Epic Dashboard

Generated 2026-11-18 from `Adiga-Implementation-Plan.md` (v0.1 Draft) and the repository at branch `m1-second-part` (HEAD `df1a15f`).

**Status key**
- **Source present:** the module or type exists in `Sources/`. This does not mean every story is done or tested.
- **Partial:** some stories have source; others are missing or stubbed.
- **Not started:** no matching source found.
- **Data unavailable:** the information was not in the plan or repo.

Status is inferred from directory and symbol evidence only. No story-level tracking exists in the repo, and no CI run for the current SHA was inspected. Per-task completion is **Data unavailable**.

## Milestones

| Milestone | Epics | Exit criterion (from plan) | Status |
|---|---|---|---|
| M0 | E0, E1, E2, E3 | Coloured rects → PNG in CI | Source present (CI workflow exists; PNG-in-CI result **Data unavailable**) |
| M1 | E4–E11 | Counter app on macOS at 60 fps | **Met, per the developer's acceptance criterion (about 58 fps or better).** Metal counter on macOS: 58.8 presented fps at 60 taps/s (586 frames over 9.95 s); frame interval mean 17.00 ms, p95 17.74 ms, worst 25.16 ms; display 120 Hz. CPU baseline `--pump-frames 600`: mean 1.14 ms, 0 over budget. Test suites for the new Skia and Metal code not run on macOS. Round 17 review stopped with blocking P2s (not part of this criterion) |
| M2 | E12, E13, E14, E15, E19 (testing utils) | Todo app + golden suite | Complete: Todo app built and checked on screen; E12, E14 (keep-alive), E15 and nested gestures done. Manual checks done. Edit menu checked on screen with nothing selected: Cut, Copy, Paste and Select All greyed out, as expected. Cmd-Q checked on screen by the developer (passes). Logitech wheel scale check dropped (no longer required); the 10-points-per-line scroll scale stays an unverified assumption. Two-finger touch scale deferred to E16 (Windows host). E19 inspector and CLI restart-on-change written; the hot-reload part of E19 is restart-based (see E19 row). Testing utilities done (`6ff78d1`, WidgetTesterTests pass). No open M2 items |
| M3 | E16, E17, E18, E10 GPU on Win/Linux | Same app on 3 desktops | Not started |
| M4 | E19 (CLI, inspector, restart), E20, E22 (optional) | Data unavailable (not defined in plan) | Not started |
| M5 | E21 | Public desktop beta | Not started |

## Epics

| Epic | Name | Milestone | Depends on | Stories | Hrs | Description | Exit criteria | Status | Evidence |
|---|---|---|---|---|---|---|---|---|---|
| E0 | Project setup, CI & risk spikes | M0 | — | 3 | 44 | Repo and package skeleton, CI matrix, Skia build spike (S1 Repo & package skeleton; S2 CI matrix; S3 Skia build & distribution) | Data unavailable (milestone exit only) | Partial | `Package.swift`, `.github/workflows/ci.yml`, `Sources/CSkia`; CI result for current SHA not inspected |
| E1 | Foundation module | M0 | E0 | 4 | 46 | Geometry, color, listenable, diagnostics/clock/threading (S1–S4) | Data unavailable | Source present | `Sources/AdigaFoundation` |
| E2 | Graphics: Paint, Path, DisplayList, Layers | M0 | E1 | 5 | 67 | Paint and styles, path, display list and canvas, layer tree and scene, images (S1–S5) | Data unavailable | Source present | `Sources/AdigaGraphics` |
| E3 | Software backend, headless host, golden tests | M0 | E2 | 3 | 35 | Backend protocols and software rasterizer, headless host, golden test infrastructure (S1–S3) | Data unavailable | Source present | `Sources/AdigaRenderer`, `Sources/AdigaSoftware`, `Sources/AdigaTesting`, `Tests/AdigaTestingTests/Goldens` |
| E4 | Framework core: Widget & Element trees | M1 | E1, E3 | 5 | 60 | Keys and widget protocols, element base, component and inherited elements, render object elements, widget builder DSL (S1–S5) | Data unavailable | Source present | `Sources/AdigaFramework/Elements`, `Widgets` |
| E5 | BuildOwner & state wrappers | M1 | E4 | 5 | 55 | BuildOwner, `@State`/`@Binding`, `@Observed`, `@Environment`, `@Widget` macro (stretch) (S1–S5) | Data unavailable | Source present (`@Observed` and `@Environment` referenced; macro **Data unavailable**) | `Sources/AdigaFramework/State`, `Elements/BuildOwner.swift` |
| E6 | RenderObject, layout & pipeline | M1 | E2, E4 | 5 | 71 | RenderObject base, BoxConstraints and RenderBox, PipelineOwner, layout render objects, root (S1–S5) | Data unavailable | Source present | `Sources/AdigaFramework/Rendering` |
| E7 | Painting, compositing & hit testing | M1 | E6 | 3 | 41 | PaintingContext, painting render objects, hit testing (S1–S3) | Data unavailable | Source present | `Rendering/RenderEffects.swift`, `RenderPointerListener.swift`, `HitTestResult.swift`, `Rendering/Boxes/RenderImage.swift` (RenderImage, E7-S2-T8) |
| E8 | Scheduler, binding & raster thread | M1 | E5, E6, E7 | 3 | 32 | Scheduler, binding, raster thread (S1–S3) | Data unavailable | Source present | `Sources/AdigaFramework/Scheduling`, `Sources/AdigaFoundation/Scheduling.swift` |
| E9 | Core widgets (layout & painting) | M1 | E5, E6, E7 | 3 | 40 | Layout widgets, painting widgets, builders and inherited data (S1–S3) | Data unavailable | Partial: S1 and S3 (except DefaultTextStyle) present; S2 complete. Golden coverage added for layout and painting widgets. `Image` widget done (E9-S2-T3); Skia draws no images yet (E10). `DefaultTextStyle` done with E12-S3 (see E12). | `Sources/AdigaFramework/Widgets/Core`, `Tests/AdigaFrameworkTests/CoreWidgetGoldenTests.swift` |
| E10 | Skia backend | M1–M3 | E3, E8, E0 spike | 3 | 55 | Skia binding, GPU surfaces, performance (S1–S3). macOS only in CI | Data unavailable | Partial (Skia binding on macOS; M1 items done incl. Metal and drawImage; T5 layer filters, T6 codecs, T7 radial/sweep gradients and blurred shadows written and passing `swift test` on macOS; perf not started; GPU surfaces on Win/Linux not started) | `Sources/AdigaSkia`, `Sources/CSkia` (`adiga_skia_draw_image`, E10-S1-T6, syntax-checked with clang, not run); performance not measured |
| E11 | macOS embedder | M1–M3 | E8, E10 | 1 | 31 | macOS host (S1) | 60 fps counter app (M1 exit) — **met under the developer's criterion** | Source present. E11-S1 tasks T1–T10 written: keyboard mapping (T6), system info, appearance and locale events with a root `MediaQuery` (T7), clipboard and cursor shapes with cursor regions (T8), live-resize coalescing (T9), lifecycle events and menu bar (T10). Tests: 329 pass with `swift test` on macOS. Checked by hand: resize, cursor regions (`Counter --cursor-demo`). Not yet checked by hand: Cmd-Q and the Edit menu state. Metal `--pump-frames 600` on macOS: frame cost mean 8.86 ms, p95 14.19 ms, worst 26.12 ms, 14 of 600 frames over the 16.67 ms budget. CPU `--pump-frames 600`: mean 1.14 ms, p95 1.43 ms, worst 2.14 ms, 0 over budget. Metal `--pump-frames 600` (second run): frame cost mean 8.32 ms, p95 10.84 ms, worst 16.57 ms, 0 over budget. Stage breakdown: drawable wait mean 7.97 ms (waiting for the display to free a drawable, so display pacing, not work); Skia render mean 0.23 ms; commit mean 0.02 ms. Live Metal run (`--metal --seconds 10 --taps-per-second 10`): display link tick interval mean 8.34 ms (about 120 Hz), worst 17.09 ms; 96 frames presented over 9.86 s (9.6 fps), so frames follow taps, not the display. Live Metal run at 60 taps per second: 586 frames presented over 9.95 s (58.8 fps), frame interval mean 17.00 ms, p95 17.74 ms, worst 25.16 ms; tick interval mean 8.34 ms, worst 12.51 ms. Close to 60 fps but below 60.0. M1 pass criterion for 'at 60 fps' not yet decided. Window shows the UI and runs (user-confirmed). Live presented-fps not yet recorded | `Sources/AdigaMacOS/MacHost.swift`, `MacMenu.swift`, `MacClipboard.swift`, `ResizeCoalescer.swift`, `MetalSurface.swift` |
| E12 | Text & fonts | M2 | E7, E10 | 4 | 81 | Text model, layout engine, text widgets, editing (S1–S4) | Data unavailable | Partial: S1 text model, S2 layout and drawing through SkParagraph (macOS), S3 `Text` widget and `DefaultTextStyle` written. Not built: S3 golden test (the software backend draws no text), S4 editing. `swift test` passes on macOS (developer run: all suites, including the E12 text tests) | `Sources/AdigaGraphics/Text.swift`, `Sources/AdigaSkia/SkiaText.swift`, `Sources/CSkia/adiga_skia.cpp` (text section), `Sources/AdigaFramework/Rendering/Boxes/RenderText.swift`, `Sources/AdigaFramework/Widgets/Core/Text.swift`, `Tests/AdigaFrameworkTests/TextRenderTests.swift`, `Tests/AdigaGraphicsTests/TextGraphicsTests.swift`, `Tests/AdigaSkiaTests/SkiaTextTests.swift` |
| E13 | Input, gestures & focus | M2 | E7, E11 | 3 | 53 | Pointer pipeline, gesture arena, focus and shortcuts (S1–S3) | Data unavailable | Partial (S1 pointer listener, MouseRegion hover and cursor; S2 arena, tap, drag, long press, double tap, trackpad pinch, GestureDetector; S3 focus, Tab and Shift-Tab, focus on tap, shortcuts. Checked on screen with `Examples/InputDemo`: hover, cursor, tap, double tap, long press, pinch, focus, Tab and shortcuts. Nested gesture competition written: one `GestureArena` per pointer shared by the hit path (innermost wins a tap; an outer drag beats a pending inner tap); recognisers exist only for handlers that are set. Checked with `NestedGestureTests` (4 tests, passing `swift test`; 330 framework tests in total). Two-finger touch scale deferred to the Windows host (E16), since touch input comes from there and cannot be tested on macOS. Focus on tap loses to an inner tap handler, which is the innermost-wins rule) | `Sources/AdigaFramework/Gestures/GestureArena.swift`, `Gestures/Recognizers.swift`, `Rendering/RenderPointerListener.swift`, `App/AppRuntime.swift` |
| E14 | Scrolling & lists | M2 | E7, E13 | 3 | 51 | Sliver core, scroll mechanics, lazy children and widgets (S1–S3) | Data unavailable | Partial (S1 and S2 written, S3 written except keep-alive; drag scrolling written and drag direction confirmed on screen with `ScrollDemo`) | `Rendering/Slivers/RenderViewport.swift`, `Widgets/Scrolling/ScrollViews.swift`, `Widgets/Scrolling/SliverChildDelegate.swift`, `Goldens/scroll_view_*.rgba` |
| E15 | Navigation & overlays | M2 | E9, E13 | 1 | 18 | Overlay and navigation (S1) | Data unavailable | Partial (S1 written): `NavigationController` (push, pop, routes), `Navigator` and `NavigatorScope` (`context.navigator`), `OverlayController`, `OverlayEntry` and `Overlay`. Only the top route is built, so popped routes lose their state; no transitions, no back-key handling, no route names. Checked with a harness (5 checks pass) and `Tests/AdigaFrameworkTests/NavigationTests.swift` (not yet run with `swift test`) | `Sources/AdigaFramework/Navigation/` |
| E16 | Windows embedder | M3 | E8, E10 | 1 | 32 | Win32 host (S1) | Data unavailable | Partial: checked on Windows: Win32 host, Direct3D 12 and CPU presentation, mouse and named-key input, plain-text clipboard, and cursor shapes and regions (frame rate measured below). Written, not yet checked on Windows: right and middle buttons, hover and horizontal wheel, multi-window (one UI thread), DPI changes, and the device-loss rebuild fix. Text drawing is in (SkParagraph via DirectWrite). Text input is not built (no character messages handled yet). Multi-monitor untested | `Sources/AdigaWin32` (`Win32Host`, `Win32D3DSurface`, `Win32Clipboard`, `Win32KeyMapping`), `Sources/AdigaSkia/SkiaD3DRenderer.swift`, `Sources/CSkia/adiga_skia.cpp` (`adiga_d3d_presenter_*`) |
| E17 | Linux embedder | M3 | E8, E10 | 2 | 48 | Wayland host, X11 fallback host (S1–S2) | Data unavailable | Not started | No Linux host source |
| E18 | Accessibility | M3 | E6, E11, E16, E17 | 2 | 39 | Semantics core, platform bridges (S1–S2) | Data unavailable | Partial: S1 written (`Sources/AdigaFramework/Semantics/`: `Semantics` widget, `RenderSemantics`, `SemanticsNode` tree built each frame in `PipelineOwner.flushSemantics`, press actions); S2 macOS bridge written and checked with VoiceOver on `TodoDemo` (`Sources/AdigaMacOS/MacAccessibility.swift`). Windows UI Automation bridge written (`4b1a0b5`, `Sources/CWin32UIA`, `Sources/AdigaWin32/Win32Accessibility.swift`), not yet checked on Windows. Linux bridge not built | `Sources/AdigaFramework/Semantics/`, `Rendering/PipelineOwner.swift`, `App/AppRuntime.swift`, `Sources/AdigaPlatform/Accessibility.swift`, `Sources/AdigaMacOS/MacAccessibility.swift` |
| E19 | Tooling, CLI, inspector & testing utils | M2–M4 | E8 | 4 | 58 | Testing utilities (S1, M2), CLI (S2), inspector (S3), hot reload / restart (S4) | Data unavailable | Partial: testing utilities written (`AdigaTesting/WidgetTester.swift`: `pumpWidget`, `pump`, finders by type, text and key, and `tap`, which covers E19-S1 T1–T3); `WidgetTesterTests` (3) pass under `swift test`; inspector (S3) written: `Inspector` walks the live element and render trees into text, `AppRuntime.inspect()` returns the dump, and Command-Shift-I prints it when `inspectorShortcutEnabled` is set (the TodoDemo sets it). Checked in a harness (dump shows the trees, names and sizes); `InspectorTests` not run with `swift test`. CLI (S2): `adiga run <product>` and `adiga watch <product>` (`Tools/AdigaCLI`, library `Tools/AdigaDevTools`); both typecheck; `SourceSnapshotTests` (6) not run with `swift test`. Hot reload (S4) is restart-on-change: `watch` polls `Sources/` and `Examples/` every second, rebuilds and relaunches. State-preserving hot reload is not built and is not feasible in Swift. Checked by the developer: `adiga watch TodoDemo` restarts the app after a source edit. `SourceSnapshotTests` (6) and `InspectorTests` (2) pass under `swift test` | `Sources/AdigaFramework/Inspector/Inspector.swift`, `App/AppRuntime.swift`, `Sources/AdigaTesting`, `Tools/AdigaDevTools`, `Tools/AdigaCLI` |
| E20 | AdigaMaterial & AdigaCupertino | M4 | E9, E13, E14, E15 | 3 | 49 | Package setup and theme, Material widgets, Cupertino widgets (S1–S3) | Data unavailable | Partial: S1 done (`swift test` passes in `Packages/AdigaMaterial`, 4 tests, and `Packages/AdigaCupertino`, 3 tests; macOS 15 minimum). S2 partly written: `MaterialButton` (filled, outlined, text; hover and pressed layers; disabled), `MaterialSwitch`, `MaterialCheckbox`, `MaterialRadio` (controlled, with `.button` role and state in the label), `MaterialCard`, `MaterialDivider`, `MaterialListTile`. `swift test` passes in `Packages/AdigaMaterial` (13 tests). Text line limit and alignment written (framework: `TextRun.maxLines` and `alignment`, `TextLayoutEngine` line limit, picture format v2, Skia shim ellipsis and alignment, `Text.lineLimit` and `multilineTextAlignment`); the Skia part is typechecked and clang-checked only, not yet run on macOS. Not started in S2: Slider (needs a horizontal drag gesture the framework does not have), Scaffold, app bar and dialog pass `swift test` (AdigaMaterial 20 tests in total): `MaterialScaffold`, `MaterialAppBar`, `MaterialDialog` with `OverlayController.showMaterialDialog` (scrim, card, actions; 7 tests). Pass `swift test` (AdigaMaterial 25 tests in total): `MaterialTabs` (labels, indicator, body of the selected tab), `MaterialTooltip` (inline bubble on hover, no delay, pushes content down), `MaterialDropdown` (inline menu, pushes content down). Framework changes pass `swift test` (root: 388 framework tests, all suites green): horizontal drag (`HorizontalDragRecognizer`, `onHorizontalDragUpdate` and `onHorizontalDragEnd` on `Listener`) and a secondary tap with its window position (`onSecondaryTapAt`). On them, passing `swift test` (AdigaMaterial 28 tests in total): `MaterialSlider` (drag only; taps do not move the thumb), `MaterialContextMenu` with `MaterialContextArea` and `OverlayController.showMaterialContextMenu`. S3 Cupertino: `CupertinoButton` (plain and filled, fades when pressed, disabled state) and `CupertinoSwitch` pass `swift test` (AdigaCupertino 8 tests in total). Dialog (`CupertinoDialog` with `OverlayController.showCupertinoDialog`) and navigation bar (`CupertinoNavigationBar`) pass `swift test` (AdigaCupertino 14 tests in total, including 6 for the bar and dialog; the dialog's title block was fixed after a tap test failed). All E20 plan items now have code and pass `swift test` (AdigaMaterial 28 tests, AdigaCupertino 14 tests); the remaining work is on-screen checks and the limits listed above (inline dropdown and tooltip, no slider tap, no toggled or slider roles). Semantics roles for checkbox, switch, radio and slider are not in the framework yet. S3 Cupertino not started (theme only). | No such targets in `Package.swift` |
| E21 | Hardening, docs & release | M5 | All | 3 | 46 | Quality, docs and samples, release (S1–S3) | Data unavailable | Not started | — |
| E22 | Multi-window support | M3–M4 | E8, E11, E16, E17 | 1 | 33 | Multi-window (S1). Decided: in scope | Data unavailable | Partial: multi-window on macOS written and confirmed on screen (`aed6148`). Windows multi-window checked on screen: the first window opens a second, the second opens a third, and clicks to each window open exactly one new window (six windows in one run; each shows its own title). Confirmed with real mouse clicks by the developer on screen: each click opens one new window, and each new window shows its own title. (Earlier, clicks were posted as WM_LBUTTONDOWN/UP messages while synthetic mouse clicks failed.) Linux not built | `Sources/AdigaMacOS/MacWindow.swift`, `Sources/AdigaMacOS/MacHost.swift`, `Examples/MultiWindowDemo` |

## E13 task status (Input, gestures & focus, M2)

The dashboard had no E13 task table. These rows cover the tasks worked so far, and the tasks named in the E13 plan that have no code yet.

| ID | Task | Status |
|---|---|---|
| E13-S2-T1 | GestureArena (per pointer; accept, reject, sweep) | Written (`Gestures/GestureArena.swift`); 4 tests in `GestureArenaTests` |
| E13-S2-T2 | Tap recogniser | Written (`TapRecognizer`, wired through `Listener(onTap:)`); tests in `GestureArenaTests` and `GestureWiringTests` |
| E13-S2-T5 | Vertical drag recogniser | Written (`VerticalDragRecognizer`, wired through `Listener(onVerticalDragUpdate:, onVerticalDragEnd:)`); tests in `GestureArenaTests` and `GestureWiringTests` |
| E13-S1-T4 | MouseRegion (hover enter and exit; cursor shape per region) | Written (`Widgets/Core/MouseRegion.swift`, `Listener(onHoverEnter:onHoverExit:hoverCursor:)`, macOS `mouseMoved`, `mouseExited` and `CursorSetting`); test in `HoverAndFocusTests`; cursor and hover checked on screen with `InputDemo` |
| E13-S2-T3 | Long press (timer through `PipelineOwner.scheduleGestureWork`) | Written (`Gestures/LongPressRecognizer.swift`); 5 tests in `LongPressTests` |
| E13-S2-T4 | Double tap (single tap waits 300 ms when a double-tap handler is set) | Written (`Gestures/DoubleTapDetector.swift`); 5 tests in `DoubleTapTests` |
| E13-S2-T6 | Scale (trackpad pinch only; `PointerPhase.magnify`) | Written; tests in `GestureDetectorTests`; two-finger touch scale not built |
| E13-S2-T7 | GestureDetector (wrapper over `Listener`) | Written (`Widgets/Core/GestureDetector.swift`); tests in `GestureDetectorTests` |
| E13-S3 | Focus and shortcuts (`FocusNode`, `FocusManager`, `Focus`, `Shortcut`) | Written: keys route to the focused node, shortcuts match held modifiers, Tab and Shift-Tab move through attached nodes in attach order, tapping a `Focus` gives it focus; tests in `HoverAndFocusTests`; checked on screen with `InputDemo` |

Test status: `swift test` ran 284 framework tests and passed on the last run. On-screen checks with `Examples/InputDemo` (hover, cursor, tap, double tap, long press, pinch, focus, Tab, shortcuts) passed, as confirmed by the developer.

Limits: competition is per listener, so nested listeners do not compete. Moves and up follow the pointer that started on a listener, even outside its bounds. Gesture tests run on the headless backend only; on-screen behaviour is unverified.

## E14 task breakdown (Scrolling & lists, M2)

Source: [Adiga-Implementation-Plan.md](Adiga-Implementation-Plan.md), E14. Status: updated for commit `5960b43`. Dependencies: E7, E13 (drag scrolling uses the E13 gesture arena, now built for taps and vertical drags).

| ID | Task | Hrs | Status |
|---|---|---|---|
| E14-S1-T1 | SliverConstraints and SliverGeometry | 4 | Written (vertical subset); `swift test` passes (336 tests, 7 new) |
| E14-S1-T2 | RenderViewport (vertical), with the RenderSliver base | 4 | Written (`RenderSliver`, `RenderViewport`, 6 tests in `RenderViewportTests`); `swift test` passes (342 tests in total) |
| E14-S1-T3 | RenderSliverList (eager children; culls painting and hit tests to the visible range) | 4 | Written (4 tests in `RenderSliverListTests`); `swift test` passes (346 tests in total) |
| E14-S1-T4 | RenderSliverGrid (fixed column count and row height, no spacing) | 4 | Written (4 tests in `RenderSliverGridTests`); `swift test` passes (350 tests in total) |
| E14-S1-T5 | RenderSliverPadding and ToBoxAdapter (vertical) | 3 | Written (`RenderSliverToBoxAdapter`, `RenderSliverPadding`, 6 tests in `RenderSliverPaddingTests`); `swift test` passes (356 tests in total) |
| E14-S2-T1 | ScrollPosition and ScrollController (no clamping; that is S2-T2) | 4 | Written (5 tests in `ScrollControllerTests`); `swift test` passes (361 tests in total) |
| E14-S2-T2 | ScrollPhysics (clamping only) | 2 | Written (`ScrollPhysics`, applied by `ScrollController` while attached); `swift test` passes (376 tests in total) |
| E14-S2-T3 | Wheel and trackpad input | 3 | Written (scroll callback on `RenderPointerListener` and `Listener`; wheel line scale is an assumption, 10 points per line); `swift test` passes (376 tests in total) |
| E14-S2-T4 | Drag scrolling (needs E13 gesture arena) | 3 | Written: `ScrollView` scrolls on vertical drag through `Listener(onVerticalDragUpdate:)` (`-dy`, same sign as the wheel); `GestureWiringTests` cover drag deltas and capture outside the box. Drag direction confirmed on screen with `Examples/ScrollDemo` (drag down moves rows down) |
| E14-S2-T5 | Scrollbar widget (vertical; thumb geometry, `RenderScrollbar`, `Scrollbar`) | 4 | Written (`ScrollbarGeometry`, 8 + 2 tests); `swift test` passes (376 tests in total) |
| E14-S3-T1 | SliverChildDelegate lazy element creation | 4 | Written for fixed-extent lists (`SliverChildDelegate`, `SliverChildRange`, `LazyListView`, `ListView.builder`); rebuilds on scroll; `swift test` passes (383 tests in total) |
| E14-S3-T2 | Keep-alive support | 4 | Written, opt-in: `KeepAliveCache(capacity:)` passed to `ListView.builder(keepAlive:)`. Rows that leave the window keep their elements (global keys, `BuildOwner.keep`/`unkeep`), up to the cap; the oldest beyond it are unmounted, and `dispose` releases the rest.  `KeepAliveTests` (4 tests, including dispose on removal) pass `swift test` (326 framework tests) |
| E14-S3-T3 | ListView, GridView, CustomScrollView and ScrollView widgets | 4 | Written (`ScrollView`, `ListView`, `GridView`, `CustomScrollView`, `Viewport`, `SliverList`, `SliverGrid`, `SliverToBoxAdapter`, `SliverPadding`); `swift test` passes (383 tests in total) |
| E14-S3-T4 | Scroll widget tests and goldens | 4 | Partial: 7 tests in `ScrollViewTests` (range arithmetic, on-screen scroll, lazy build); 3 golden tests in `ScrollGoldenTests` with baselines in `Goldens/` (`scroll_view_top`, `scroll_view_scrolled_50`, `lazy_list_row_400`). The baselines were generated by the renderer and reviewed by eye (confirmed by the developer) |

Story totals: S1 19 h, S2 16 h, S3 16 h. Epic total 51 h.

## E12 task breakdown (Text & fonts, M2)

Spike result: the m144 macOS library (`libSkiaAll.a`) contains SkParagraph, SkShaper and SkUnicode. Their headers are
not in the bundle, so `scripts/skia/fetch-skia.sh` now copies the paragraph, shaper and unicode headers and the Skia
`src/` tree into the artifact bundle. The CoreText font manager renders text on macOS. Windows has the paragraph
library built but not linked, so text is not drawn there yet.

| Task | Scope | Status |
|------|-------|--------|
| E12-S1-T1 | Text model: `FontWeight`, `TextStyle`, `TextRun`, `TextLayoutResult`, `TextLayoutEngine` | Written (`AdigaGraphics/Text.swift`); tests in `TextGraphicsTests` |
| E12-S1-T2 | `DrawCommand.drawText`, `Canvas.drawText`, bounds, PictureCodec tag 14 | Written; round-trip and bounds tests in `TextCanvasTests` |
| E12-S2-T1 | Measure and draw through SkParagraph (`adiga_skia_measure_text`, `adiga_skia_draw_text`, `SkiaTextLayout`) | Written; shim syntax-checked; measurement and pixel drawing checked by harness; `SkiaTextTests` (macOS) |
| E12-S2-T2 | Backend wiring: `RenderBackend.textLayout`, `PipelineOwner.textLayout`, set by `AppRuntime`; `SkiaBackend` draws text; `SoftwareBackend` skips it | Written; `ApproximateTextLayout` is the default when no backend measures text |
| E12-S3-T1 | `RenderText`: wraps at the maximum width, natural size without one, one `drawText` per paint | Written; 5 tests in `RenderTextTests`; layout checked by harness |
| E12-S3-T2 | `Text` widget and `DefaultTextStyle` (inherited, like `MediaQuery`) | Written (`Widgets/Core/Text.swift`); `updateShouldNotify` tested; checked on screen with `Examples/TextDemo`: wrapping, line breaks, inherited style, bold italic run, empty text (one 16-point line of gap, kept on purpose to match Flutter) |
| E12-S3-T3 | Golden test for text | Written (`Tests/AdigaFrameworkTests/TextGoldenTests.swift`, Skia backend, macOS only): `text_wrapped_paragraph` and `text_inherited_and_run_style` baselines, reviewed by eye. Baselines depend on the macOS font manager |
| E12-S4 | Editing: `TextEditingValue` (selection, insert, delete, caret moves), `TextEditingController`, `TextEditingKeys`, `RenderEditable`, `TextField`; `KeyEvent.characters` from macOS; caret geometry from SkParagraph (`adiga_skia_text_caret_x`, `adiga_skia_text_offset_at_x`); click places the caret through `LocalPointerDownHandler` | Written, single line only. Tests in `TextEditingTests` (model, keys, clipboard, `TextField` through the runtime), `TextCaretTests`, `SkiaTextTests`. Checked with a harness (22 checks, all pass, including the Skia caret round trip and clipboard keys). Command-A, C, X and V (select all, copy, cut, paste) through `TextField(clipboard:)`. Not built: blinking caret (needs timed redraws), multi-line fields, input methods (composition), Windows text input |

Not built: Windows text drawing, text alignment, rich spans, font fallback beyond SkParagraph's defaults.
E12-S4 limits are listed in its row above.

## Open gates on the current branch

- **Review:** round 17 is `stopped`. Blocking P2s open: LR-100, LR-108, LR-117, LR-118, LR-119, LR-120, LR-121 (see the local review store).
- **M1 exit:** met per the developer's criterion (about 58 fps or better), with the measured results above. `swift test` on macOS: 310 tests in six runs, no failures in the output (includes SkiaDrawImageTests, the Skia-vs-software checks, the gradient, layer-filter, shadow and PNG codec tests). Metal code is not covered by tests. CI `build-and-test` passed on macOS-15 and ubuntu-24.04 on commit `d81c944` ("M1 Second part", branch `m1-second-part`), ci.yml push run, Success, 8m 58s. Nothing open for M1 from this list.
- **Decisions pending:** `ThreadRasterExecutor` removal (LR-049), `Binding` → `AdigaBinding` rename (LR-058), `EnvironmentScope` semantics (LR-113), `Opacity`/`ClipRRect` validation (LR-116), E22 scope.

## Notes

- Hours are the plan's estimates, excluding contingency of 25–30%. They are assumptions, not validated with a team.
- Plan wording: "Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner."

## Windows measurements (E16)

Counter, Release build, `--pump-frames 300`, 480×320 window, Skia m160 Shared build on Windows 11 (windows-2022 toolchain, Swift 6.4.2). Frame cost is CPU time per frame in pump mode, not display cadence. GPU time comes from D3D12 timestamp queries.

| Path | Frame cost (mean / p95 / worst) | GPU frame time (mean / p95) | Notes |
|---|---|---|---|
| Direct3D 12 (default) | 0.43 / 0.52 / 9.68 ms | 0.36 / 0.46 ms (298 samples) | Presents through a DXGI swap chain; the window resize was exercised |
| CPU raster (`--cpu`) | 4.95 / 7.00 / 11.96 ms | n/a | StretchDIBits present; opaque background |

Presented frame rate (E16 step 1.1), Release build, `--seconds 10 --taps-per-second 60`, 480×320 window, same machine. Two runs:

| Run | Frames presented | Presented fps | Interval mean / p95 / worst |
|---|---|---|---|
| 1 | 483 over 9.97 s | 48.3 | 20.68 / 20.75 / 235.79 ms |
| 2 | 490 over 10.00 s | 48.9 | 20.45 / 20.87 / 244.14 ms |
| 3 (both displays at 60 Hz) | 586 over 9.98 s | 58.6 | 17.05 / 17.06 / 226.79 ms |

Run 3 meets the M1 criterion of about 58 fps (macOS: 58.8 fps on a 120 Hz display). Before the change, both displays were set below 60 Hz: `DISPLAY1` at 30 Hz and `DISPLAY2` at 50 Hz (`EnumDisplaySettingsW`). Both offer 60 Hz modes. The 48 to 49 fps of runs 1 and 2 matched the 50 Hz `DwmFlush` rate, and the rate did not change when the window moved to `DISPLAY1`. With the refresh rate at 60 Hz, `DwmFlush` returned at 60 Hz (mean 16.67 ms, p95 17.18 ms, 299 returns over 5 s). The worst frame of about 227 ms is in every run. The Counter report now prints the first intervals and the position of the worst one: in run 4 (both displays at 60 Hz, release build), the worst interval is number 1, the gap between the first and second presented frames (226.58 ms). The next intervals are 17.69, 15.92, 16.63 and 16.47 ms. So the outlier is the first frame, probably startup work (the first frame's setup, shader or pipeline creation, or the window's first show), not a steady-state stall. Run 4: 583 frames over 9.98 s, 58.3 fps, interval mean 17.14 ms, p95 17.04 ms. `DwmGetCompositionTimingInfo` failed with `0x88980090` for every struct size and handle tried, so the composition rate was not read directly.

Translucent CPU raster readback (480×320 frame with a translucent layer, 200 renders, `SkiaBackend.render`):

| Readback | Translucent frame | Opaque frame |
|---|---|---|
| Skia straight-alpha conversion (before) | 10.87 ms | 0.57 ms |
| Premultiplied readback plus C++ unpremultiply (commit `2dbb988`) | 5.43 ms | 0.59 ms |

Not measured or not tested: DPI scaling (the display scale was not changed), multi-monitor (one display on the test machine), device loss (the rebuild path exists but has not run). Named keys and the clipboard were checked live (keys by sending input to the window; clipboard by a round trip). Printable text input is not implemented on either platform yet.
