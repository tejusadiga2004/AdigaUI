# Plan: implementing the core widget gaps

This plan turns the gaps in [core-widget-gaps.md](core-widget-gaps.md) into ordered work. Each item has a size (S, M or L),
its dependencies, and the tests that should prove it. Sizes are relative effort, not dates.

Ground rules, from [CONTRIBUTING.md](../CONTRIBUTING.md) and [AI-KNOWLEDGE.md](../AI-KNOWLEDGE.md):

- Put the task ID in each commit message (for example `E9-S1-T4`). The IDs below are new, so add them to
  `Adiga-Implementation-Plan.md` when work starts.
- One behaviour per commit. Run `swift test` and check the goldens before each commit.
- Every new visible behaviour gets a golden test, or a unit test where a golden makes no sense.
- Layering: widgets in `AdigaFramework/Widgets`, render objects in `AdigaFramework/Rendering`, no Skia types outside
  `AdigaSkia`.

## Phase 0: verify before building (S)

Results are in the section below.

Nothing in this plan is verified against a running build yet, because `swift build` is blocked in the development
sandbox. Phase 0 runs outside the sandbox first.

1. Run `swift test` on macOS and record the result. Fix any failures already present, because later phases need a green
   baseline.
2. Settle each "verify" item in the gap document by reading the code and running a small example:
   - `Text` alignment (`multilineTextAlignment`)
   - `TextField` copy, paste and select-all
   - `ListView` lazy children and `ListView.builder`
   - `Flex` flex factors and `Expanded(flex:)`
   - encoded image decoding (PNG and JPEG)
   - the Metal surface status (the spec and the README disagree)
   - `Navigator` and `Overlay` completeness against E15
3. Update `core-widget-gaps.md` with the results. Items that turn out to be done drop off the plan.

**Exit:** a green test run and a gap document with no "verify" markers.

## Phase 0 results

Status: done, except for the full macOS `swift test` run, which needs the developer's machine (see step 1).

1. **Baseline tests.** Run through a harness outside SwiftPM, because `swift build` is blocked in the sandbox: 409 framework tests and 29 Foundation tests pass. Six framework files were left out because they need Skia, Metal or Windows APIs. Before Phase 1, the developer's last full run (per the milestone dashboard) passed. A complete `swift test` run still needs to be recorded.
2. **"Verify" items:**
   - Text alignment: implemented (`multilineTextAlignment`). Resolved.
   - TextField copy, paste and select-all: implemented (`TextEditingKeys.swift`). Resolved.
   - ListView lazy children: implemented (`ListView.builder`, `KeepAliveCache`). Resolved.
   - Flex factors and `Expanded(flex:)`: implemented and tested. Resolved.
   - Encoded image decoding: implemented through `SkiaImageCodec` on macOS and Windows. No Linux decoder.
   - Metal surface: implemented (`SkiaMetalRenderer`, `MetalSurface.swift`). The spec is stale.
   - Navigator and Overlay: partial, with the limits from the milestone dashboard. Recorded in the gap document.
   - GestureDetector subset: not verified in Phase 0.
3. **Gap document updated** with each result. Stale doc comments are marked as stale, not removed.

Stale documentation found (fix as part of Phase 4 or on its own):
- `RenderText.swift`, `TextField.swift`, `RenderImage.swift`, `Flex.swift`, `RenderSliverList.swift` comments name features that exist.
- `Adiga-Skia-Backend-Spec.md` marks Metal and encoded codecs as not implemented.
- `Adiga-Milestone-Dashboard.md` says E12 editing is not built, but `TextEditingKeys.swift` exists.

**Exit:** the gap document has no "verify" markers left. The full `swift test` run is still open.

## Phase 1: layout correctness (highest impact)

**Status: implemented** (not yet run on a built package; see the commit notes). P1-4 keeps Flutter's child-less rule, pending your decision.

These are the gaps that most often break a simple layout.

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P1-1 | `Column` and `Row` cross-axis alignment: `start`, `center`, `end`, `stretch`. Stretch gives each child the full cross size. | M | Phase 0 |
| P1-2 | `Column` and `Row` main-axis alignment: `start`, `center`, `end`, `spaceBetween`, `spaceAround`, `spaceEvenly`. | M | P1-1 |
| P1-3 | `SizedBox.expand` and `SizedBox.shrink`. | S | none |
| P1-4 | Decide and document the child-less `ColoredBox` and `ConstrainedBox` rule. Either keep Flutter's (smallest) and document it, or change `ColoredBox` to fill. The golden `flexExpandedAndSpacer` depends on the current rule. | S (decision) | your decision, see below |
| P1-5 | Golden and unit tests for `Container` alignment, margin, decoration, constraints, transform and expansion, and for `LimitedBox`. | M | P1-4 |
| P1-6 | `Align` and `RenderAlign`: an explicit child-less case test, so the loosened-constraints behaviour is locked in. | S | none |
| P1-7 | `Padding` directional insets (`EdgeInsetsDirectional`). | S | none |

**Exit:** a column of `ColoredBox` children with `stretch` fills the column width; `Container` tests pass.

## Phase 2: flex, stack, wrap and fitted layouts

**Status: P2-1 to P2-4 implemented; P2-5 deferred.** Tests: `Phase2LayoutTests.swift`, 11 cases, all passing in the harness. P2-5 (intrinsic sizes) is deferred because nothing in Phases 1 to 2 needs it. Wrap alignment works from the explicit sizes that the layout already has. Revisit when a layout needs an intrinsic size.

Also in this phase: `MainAxisAlignment.distribute(leftover:count:)` is one shared spacing rule for `Flex` and `Wrap`. `BoxFit.scaleDown` was added, and `RenderImage` handles it too.

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P2-1 | `Stack`: alignment of non-positioned children and `StackFit` (`loose`, `expand`, `passthrough`). | M | none |
| P2-2 | `Wrap`: run alignment and cross alignment. | M | P1-1 (shared alignment enum) |
| P2-3 | `FittedBox`: alignment other than centre, and `scaleDown`. | S | none |
| P2-4 | `AspectRatio`: apply the ratio before the constraints clamp, or document the current order and add a test for an extreme ratio. | S | none |
| P2-5 | Intrinsic sizes (`minIntrinsicWidth`, `maxIntrinsicWidth` and their height forms) on `RenderBox`, then used by `Align`, `Flex` and `Wrap`. | L | P1-1, P2-2 |

P2-5 is the largest item. It changes the layout protocol, so do it only when a real layout needs it. Until then, use the
explicit sizes that P1 and P2 already provide.

**Exit:** a `Row` with a `Stack` child and a `Wrap` that aligns its runs both render as golden images.

## Phase 3: paint and effects

**Status: complete for Skia.** P3-1, P3-2, P3-3 (linear, radial and sweep), P3-4, P3-5, P3-6, P3-7 and P3-8 are done. Skia is assumed to be present on every platform, so the software backend is not being extended: software shadow blur, software image decoding and software repeat or filtering were dropped. The software backend draws one nearest-neighbour tile for tiled images, and the image decoder is `SkiaImageCodec`. What remains is on-screen checking on a machine that can build the Skia shim.

- P3-1 and P3-2: `CornerRadii` and `BorderSides` on `DecoratedBox` and `BoxDecoration`. Different edges are drawn as bands, so their corners are square.
- P3-3: `LinearGradient`, `RadialGradient` (centre, radius as a fraction of the shorter side) and `SweepGradient` (centre, start and end angles) on `DecoratedBox` and `BoxDecoration`. The linear gradient wins when several are set, then radial, then sweep. These use the existing `Shader` cases, which both backends draw.
- P3-5: `clipShape(.circle)` already exists as `ClipOval`, so no change was needed.
- P3-6: `Container(foregroundDecoration:)`, and `DecoratedBox(paintsForeground:)`.
- P3-4 (shadow blur): done for Skia (`adiga_skia_draw_shadow`). The software backend ignores the blur, by decision.
- P3-7 (decoding): done for Skia. `SkiaImageCodec` decodes PNG, JPEG, WebP, GIF, BMP and ICO. No software decoder, by decision.
- P3-8 (repeat modes and filtering): done for Skia. `Image(repeatMode:filterQuality:)` records `DrawCommand.drawImageTiled`. The Skia shim (`adiga_skia_draw_image_tiled`) builds a repeating shader and samples nearest, linear with mipmaps, or Mitchell cubic. The software backend draws one tile.
- Not checked on a machine yet: the Skia output. The C++ shim passes a syntax check against the Skia headers, with and without `ADIGA_SKIA_ENABLED`, and `AdigaSkia` typechecks. Nothing links or runs it here.

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P3-1 | Per-corner radius on `BoxDecoration` and `DecoratedBox`. | S | none |
| P3-2 | Per-side borders (`top`, `right`, `bottom`, `left`, each with width and colour). | M | P3-1 |
| P3-3 | Linear gradients on `BoxDecoration` (colours and stops, begin and end alignment). Radial and sweep gradients come later. | L | Skia backend parity (see P7-4) |
| P3-4 | Shadow blur: check on screen, and fix any backend that ignores it. | S | none |
| P3-5 | `clipShape(.circle)` through `ClipOval`, with the child's size known at layout time. | M | none |
| P3-6 | `Container.foregroundDecoration`. | S | P3-1 |
| P3-7 | Image decoding of PNG and JPEG through the Skia codec, plus a software fallback for the CPU path. | L | Phase 0 result on decoding |
| P3-8 | `Image` repeat modes and high-quality filtering. | M | P3-7 |

**Exit:** a golden for each decoration shape, and a golden for each decoded image file.

## Phase 4: text and input

**Status: P4-3, P4-5 and P4-6 done; P4-7 needs machines.**
- P4-5 (multi-line `TextField`, Flutter's `maxLines`): `TextField(maxLines:)`, default 1. Anything else, including nil, is multi-line. The text wraps at the field's width, the field grows to `maxLines` and then scrolls, Enter inserts a newline, and Up and Down move between wrapped lines, keeping the column. The selection is drawn line by line. The engine gained `caretPosition`, `utf16Offset(at:)` and `lineHeight` (`TextLayoutEngine`). The approximate engine has a line model. Skia uses the paragraph's own geometry (`adiga_skia_text_wrapped_caret`, `adiga_skia_text_wrapped_offset`), syntax-checked with and without `ADIGA_SKIA_ENABLED`. Tests: `MultilineTextFieldTests.swift`, 9 cases. Not checked on screen.
- P4-3 (input methods): while a composition is in progress, the editing keys, Enter and the clipboard keys are left to the input method and not applied. The composition is still drawn inline and underlined, and the caret rectangle still goes to the host for the candidate window. Full marked-text behaviour on each platform needs a real IME to check.
- P4-6 (rich text, Flutter's `TextSpan`): done for Skia. See `TextSpanTests.swift` and `RichTextTests.swift`. Not checked on screen.
- P4-7 (Windows and Linux text checks): needs those machines.

## Phase 5: scrolling, lists and gestures

**Timers (built for P4-4 and P5-2).** `PipelineOwner.timers` (a `FrameTimers`: `after` and `now`) is set by `AppRuntime` from the run loop and the clock. Render objects use it to animate. The scrollbar fades 0.6 s after the content stops, over 0.3 s (`ScrollbarFade`). A focused `RenderEditable` blinks its caret every 0.5 s, restarting on each edit or focus change, and starts its blink on first layout when it is already focused. Without timers, the bar stays visible and the caret stays on. Tests: `FrameTimerTests.swift`, 6 cases. The blink and fade are checked by a hand-run timer queue, not on screen.

**Status: all of Phase 5 (P5-1 to P5-10) implemented.** Added in the last batch: `RenderViewport` takes `reverse` (content is mirrored along the axis, hits too) and `cacheExtent`; slivers get `SliverConstraints.axis`, `cacheOrigin` and `remainingCacheExtent`. A sliver can return `SliverGeometry.scrollOffsetCorrection`; `RenderSliverList` anchors on its first visible row, so inserting rows above keeps it in place, and the viewport reports the new offset through `onScrollOffsetCorrected` (`ScrollController` follows it). A newly chosen anchor asks for no correction. `SliverPadding` and `SliverToBoxAdapter` work on both axes. `GestureDetector` has `onHorizontalDragUpdate/End`, so horizontal views drag, and the horizontal `Scrollbar` exists. `SliverChildDelegate.key(at:)` and `ListView.builder(keyForIndex:, cacheExtent:)` keep rows across delegate changes; element keep-alive (P5-4) is `KeepAliveCache`. Tests: `Phase5ScrollingTests.swift`, 5 cases, plus the earlier Phase 5 files; 474 tests pass in the harness. Not seen on screen: drags, the horizontal bar and reverse painting. Earlier notes: P5-2: dragging the bar moves the content so the thumb follows the pointer, by `ScrollbarGeometry.contentDelta`. The track length comes from a `LayoutBuilder`, so the bar gets its own constraints. The drag reaches the bar's `GestureDetector` through the gesture arena, and `RenderScrollbar` is a hit target over its whole track. The fade-out is not done: it needs a timer that repaints the bar, and render objects cannot reach the run loop yet (same blocker as P4-4). Tests: `ScrollbarDragTests.swift`, 3 cases. P5-1: the scroll axis is in `SliverConstraints.axis` and `RenderViewport.axis`, and `RenderSliverList` stacks its rows left to right when horizontal. `ScrollView`, `ListView` and `Viewport` take `scrollDirection`. A horizontal view takes `dx` from wheel and trackpad input, or `dy` when `dx` is zero. It has no scrollbar (P5-2), and it does not respond to horizontal drags (P5-10). The grid and `LazyListView` stay vertical. Tests: `HorizontalScrollTests.swift`, 3 cases. `RenderSliverGrid` takes `crossAxisSpacing`, `mainAxisSpacing`, `childAspectRatio` and `childHeights`, and `SliverGrid` and `GridView` pass them through. Spacing goes between cells, not at the edges. A row is as tall as its tallest cell. Tests: `RenderSliverGridSpacingTests.swift`, 3 cases, passing in the harness.

Not started, with the reason:
- Done: P5-10 (horizontal drags): horizontal drags need the gesture work in P5-2.
- P5-2 fade-out: done (see the timers note under Phase 5).
- Done: P5-4, P5-5, P5-6, P5-7, P5-8 (keep-alive for slivers, nested slivers and reversed axes, anchors, cache extent, delegate changes): each changes the sliver protocol or the list's state handling, so each needs its own design.
- Done: P5-9 (horizontal sliver padding and adapter): depends on P5-1.

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P5-1 | Horizontal `Scrollbar` and horizontal scrolling for `ListView` and `GridView`. | M | none |
| P5-2 | `Scrollbar` thumb drag and fade-out. | M | gesture arena (E13 is partly done) |
| P5-3 | `GridView` spacing, aspect-ratio cells and per-child main-axis extents. | M | none |
| P5-4 | Keep-alive for sliver children (`KeepAliveCache` and `RenderSliver`). | M | none |
| P5-5 | Sliver children inside slivers, and reversed axes for `Viewport`. | L | P5-1 |
| P5-6 | Scroll anchors, so a list keeps its position when items are inserted above it. | M | P5-5 |
| P5-7 | Cache-extent painting for lists. | M | P5-4 |
| P5-8 | `LazyListView` rows that survive a change to the delegate. | M | none |
| P5-9 | Horizontal `SliverPadding` and a `SliverToBoxAdapter` that reports its size on request. | S | P2-5 for the size part |
| P5-10 | Horizontal `GestureDetector` drags, if Phase 0 confirms them missing. | M | gesture arena |

**Exit:** a horizontal list with a draggable scrollbar and kept-alive rows, each with a golden or an interaction test.

## Phase 6: state, theme, semantics

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P6-1 | User `initState` and `dispose` hooks (E5-S2-T5). | M | none |
| P6-2 | `Theme` text styles and the full theme data. | M | P6-1 is not needed; independent |
| P6-3 | `MediaQuery` data: safe-area insets, text scale and platform brightness. | M | Phase 7 for real values |
| P6-4 | Semantics roles: `toggled`, `slider`, `checkbox`, `radio`, with their values. | M | E18 bridges (Phase 7) |
| P6-5 | `accessibilityHint` on `accessibilityLabel`, so a label can carry a hint. | S | none |
| P6-6 | Hover repeat for `MouseRegion`, when the pointer stays still inside. | S | none |

**Status: implemented in the framework; platform values and Windows output remain (Phase 7).**
- P6-1: already present (`ComponentWidget.initState` and `dispose`, called by `ComponentElement` on mount and unmount; tests in `StateE5Tests.swift`).
- P6-2: `Theme` now has `brightness`, `background`, `surface`, `onSurface`, `error`, `divider` and a `TextTheme` (`headline`, `title`, `body`, `label`, `caption`). Only `accent` is required; the rest default to a light or dark set. Dependents rebuild when any value changes.
- P6-3: `MediaQueryData` has `safeAreaInsets`, `textScaleFactor` and `platformBrightness`. The runtime still reports zero insets and scale 1, because the hosts do not supply real values yet (Phase 7).
- P6-4: `SemanticsRole` has `checkbox`, `radio`, `toggle` and `slider`. `Semantics` takes `value` and `toggled`, and `.accessibilityToggle(_:role:label:onTap:)` and `.accessibilitySlider(value:label:)` are shortcuts. They pass through `SemanticsNode` and `AccessibilityNode`. The macOS bridge maps them to AppKit roles, sets the value (1 or 0 for toggles), and gives a switch the `switch` subrole. The Windows bridge announces them as buttons; adding UI Automation toggle and range patterns in `CWin32UIA` is open.
- P6-5: already present (`Semantics(hint:)`, `.accessibilityHint`).
- P6-6: after each frame the runtime hit-tests again at the last hover position, so content that moves under a still pointer gets enter and exit. It does not send repeated hover events while nothing changes.
- Tests: `Phase6Tests.swift`, 8 cases; 481 tests pass in the harness. The VoiceOver and Windows output are not checked on a machine.

**Exit:** a switch reads as "on" to VoiceOver; `initState` runs once and `dispose` runs on removal, with tests.

## Phase 7: platforms and runtime

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P7-1 | Windows verification of the core widgets, including DPI and multi-monitor. | M | Windows machine |
| P7-2 | Linux embedder (E17): host, GPU surface and input. | L | decision on Wayland or X11 |
| P7-3 | Skia on Linux (E10-S2-T2), so text works there. | L | P7-2 |
| P7-4 | Skia parity for the decoration features in Phase 3. | M | Phase 3 |
| P7-5 | Metal surface status: confirm, and fix the spec or the code. | S | Phase 0 |
| P7-6 | Raster cache and shader warm-up (E10-S2-T5, T6). Only if profiling shows a need. | M | profiling data |
| P7-7 | Hot reload that keeps state (E19-S4). | L | design decision |
| P7-8 | Animations. There is no animation API yet. | L | design decision |
| P7-9 | Device-pixel-ratio handling in the view, multiple views, and hit-test transforms. | M | P7-1 |

**Status (Linux and verification items left out on request).**
- P7-8 animations: done, following Flutter. `Curve` (`linear`, `easeIn`, `easeOut`, `easeInOut`, `fastOutSlowIn`, `bounceOut`, `cubic`, `flipped`, `interval`), `Tween`, and `Lerpable` for `Double`, `Offset`, `Size`, `Rect`, `EdgeInsets` and `Color`. `AnimationController` (`forward`, `reverse`, `animate(to:curve:)`, `repeat(reverse:)`, `stop`, `reset`, `dispose`, status callback) is a `ChangeNotifier`, so `ListenableBuilder` rebuilds as it runs. It steps in the frame scheduler's transient phase through `TickerScope` and `context.tickerScheduler`, which `runApp` provides. Implicit widgets: `TweenAnimationBuilder`, `AnimatedOpacity`, `AnimatedPadding`, `AnimatedContainer` (width, height, color, padding). With no runtime, a change shows the new value at once. Tests: `AnimationTests.swift`, 18 cases, with a manual ticker and the headless runtime. Not done: `AnimatedSwitcher`, `Hero`, physics-based springs, and a reduced-motion setting.
- P7-9: `SystemInfo` now carries `safeAreaInsets` and `textScaleFactor`, and the runtime publishes them to `MediaQuery` at start and on `systemInfoChanged`. A resize with a new scale already updated `MediaQuery`; tests added. Hit-test transforms already worked (`RenderTransform` uses the inverse matrix). No host reports real safe-area or text-scale values yet, so they stay zero and 1. Multiple views are not done: they need a multi-window host.
- P7-4: not needed now. Skia is the only backend for the Phase 3 features, so there is no second backend to match.
- P7-7 (hot reload that keeps state): done by serialising `@State` across the restart. A `@State` whose value is `Codable` is saved as JSON, keyed by its element path (component types and sibling positions) and its index. `AppRuntime` reads the file named by `ADIGA_STATE_FILE` at start and rewrites it after any frame where the state changed; `adiga watch` sets it to `.build/adiga-state/<product>.json` and clears it at the start of a session. A value that no longer decodes is dropped. Not kept: non-`Codable` `@State`, `@Observable` models, `@Environment`, focus and scroll positions. Tests: `StateRestorationTests.swift`, 5 cases. The watch loop itself was typechecked, not run.
- P7-6 (raster cache, warm-up): not started, by the plan's own rule (profiling data first).
- Left out on request: P7-1 and P7-5 (verification), P7-2 and P7-3 (Linux).
- Tests: 501 pass in the harness. The timing of animations on a real display is not checked.

**Exit:** the same golden set passes on macOS, Windows and Linux.

## Phase 8: Material and Cupertino

| ID | Item | Size | Depends on |
| --- | --- | --- | --- |
| P8-1 | Block (`@WidgetBuilder`) syntax for container children: `MaterialCard`, `MaterialScaffold` body, `MaterialDialog`. | S | your decision, see below |
| P8-2 | `MaterialDropdown` and `MaterialTooltip` floating over content, through `Overlay`. | M | E15 overlays |
| P8-3 | Tooltip delay (needs timers from P4-4). | S | P4-4 |
| P8-4 | `MaterialSlider` tap to set the value. | S | none |
| P8-5 | Cupertino dark appearance. | M | P6-2 (theme) |
| P8-6 | Material and Cupertino goldens for each widget. | M | none |

**Status: implemented in the Material and Cupertino packages, with two framework additions.**
- P8-1: block forms for `MaterialCard`, `MaterialScaffold` (body) and `MaterialDialog` (and `showMaterialDialog`), as extra initialisers. The `message:` forms are unchanged. This took the `@WidgetBuilder` decision as proposed.
- P8-2: `MaterialTooltip` and `MaterialDropdown` take an optional `overlay: OverlayController`. With one, the bubble or list is inserted into the overlay at the widget's window position (new `Element.globalFrame`), takes no layout space, and a dropdown's scrim closes it on an outside tap. With nil they keep the old inline behaviour. They do not find an `Overlay` on their own; no inherited overlay exists yet. Not moved to fit near a window edge.
- P8-3: the tooltip waits `waitDuration` (500 ms default) before showing. It uses an `AnimationController` as the timer, so it needs the ticker from Phase 7. Leaving early cancels it.
- P8-4: `MaterialSlider` sets the value on a tap. This needed `onTapAt` on `Listener`, `GestureDetector` and `RenderPointerListener`, which reports the tap in the widget's own coordinates.
- Roles: Material switch, checkbox, radio and slider, and `CupertinoSwitch`, now use the Phase 6 roles (`toggle`, `checkbox`, `radio`, `slider`) with `toggled` and `value`, so the state is no longer in the label.
- P8-5: `CupertinoTheme` has switch tracks, alert background, separator, destructive colour and `brightness`; `CupertinoTheme.dark()`, `CupertinoTheme.system(_:)` and `CupertinoColors.Dark`. With no theme above, `context.cupertinoTheme` follows `MediaQuery.platformBrightness`. Buttons, switch, navigation bar and alert all read the theme.
- P8-6: golden images for buttons, selection controls, slider, tabs, surfaces, scaffold, open dropdown, tooltip, dialog and context menu (Material, light and dark where it matters), and for buttons, switches, navigation bar and alert (Cupertino, light and dark): 21 goldens (13 Material, 8 Cupertino) under each package's `Tests/.../Goldens`. They are rendered by the software backend, which draws no text, so they check shapes, colours and layout, not labels. A Skia golden pass on a Mac is still to do.
- Tests: package suites go from 43 to 75 in the harness; the framework suite is 509. The packages were built with `swiftc` against the framework, not with `swift test`.
- Not done: a Material theme that follows the system appearance on its own, an inherited overlay so the floating forms need no argument, and edge-aware placement.

**Exit:** dropdowns float over content, and the Material widgets have block syntax.

## Order of work

1. Phase 0 (verification): required first.
2. Phase 1 (layout), then Phase 2, because most apps need these.
3. Phase 6 items P6-1 and P6-5 in parallel with Phase 3 (they are independent).
4. Phase 4 and Phase 5.
5. Phase 7 (platforms) once the core is stable on macOS.
6. Phase 8 alongside the Phase 2 and Phase 4 work it depends on.

## Decisions needed before starting

1. **Child-less `ColoredBox` (P1-4).** Keep Flutter's rule and document it, or make `ColoredBox` fill the space it is
   given. The first is compatible with Flutter. The second is easier to use.
2. **Cross-axis API name (P1-1).** Use `crossAxisAlignment` with a `.stretch` case, as Flutter does, or a new name.
3. **Block syntax for Material containers (P8-1).** Confirm the `@WidgetBuilder` change I proposed earlier.
4. **Linux windowing (P7-2).** Wayland first, X11 fallback, or X11 only.
5. **Web (not in this plan).** A browser target needs a new embedder and a WebAssembly build. Decide whether it is in scope.
6. **Animations and hot reload with state (P7-7, P7-8).** Both need design work before any code.

## Testing and verification per phase

- **Goldens:** one per visible behaviour, on the software backend where possible, and Skia where text is involved.
- **Unit tests:** for render-object logic that is hard to see in a golden, such as constraint arithmetic.
- **Interaction tests:** for input, using the headless host and the `TextField` tests as the model.
- **Platform checks:** Phase 7 items need a real machine; mark them "not checked" until one has run them.

## Risks

- **The layout protocol (P2-5)** is the riskiest change. Keep it isolated, and ship the earlier phases first.
- **Golden churn.** Changing layout rules (P1-4) will update existing goldens. Review each diff before accepting it.
- **Skia parity (P7-4)** can diverge from the software backend. Add a parity golden for each new paint feature.
- **Text baselines** differ between macOS and other platforms, so text goldens stay local-only until P4-7.
