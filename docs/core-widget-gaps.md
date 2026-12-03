# Core widgets: what is not implemented

This lists the core widgets in `AdigaFramework` and, for each, the parts that are not implemented yet. It is built from the
doc comments in `Sources/AdigaFramework` (the "Not yet" and "subset" notes), plus the limits in
[writing-an-app.md](writing-an-app.md) section 13 and the modifiers table in [widgets.md](widgets.md).

Status of this document:

- **Source:** doc comments and code read on 2026-12-01. Nothing was built or run, because `swift build` is blocked in the
  development sandbox. Check each item against the code before relying on it.
- **Conflicts:** where two sources disagree, both are listed and marked "verify".
- **Not exhaustive:** widgets without a "Not yet" note are not listed, which does not mean they are complete.

Items marked **(review)** were found while reviewing `Container` and `ColoredBox` sizing, not from a doc comment.

## Contents

1. [Text and editing](#1-text-and-editing)
2. [Layout boxes](#2-layout-boxes)
3. [Rows, columns and stacks](#3-rows-columns-and-stacks)
4. [Effects and clipping](#4-effects-and-clipping)
5. [Gestures, pointers and cursors](#5-gestures-pointers-and-cursors)
6. [Focus](#6-focus)
7. [Scrolling and lists](#7-scrolling-and-lists)
8. [Navigation and overlays](#8-navigation-and-overlays)
9. [State and builders](#9-state-and-builders)
10. [Inherited data](#10-inherited-data)
11. [Semantics (accessibility)](#11-semantics-accessibility)
12. [Material and Cupertino](#12-material-and-cupertino)
13. [Modifiers](#13-modifiers)
14. [Platform and runtime](#14-platform-and-runtime)

---

## 1. Text and editing

### `Text` (`Widgets/Core/Text.swift`, `Rendering/Boxes/RenderText.swift`)
- Editing, selection and rich spans (one style per `Text`).
- ~~Text alignment~~ Resolved (Phase 0): `multilineTextAlignment(_:)` is implemented and `RenderText` takes an `alignment`. The `RenderText.swift` comment is stale.
- Checked on macOS only for on-screen output. On Windows and Linux the Skia text tests pass; on-screen text is not verified there.
- Text inside an unbounded width does not wrap, and a `Text` with no parent width takes its natural width (by design).

### `DefaultTextStyle` (`Widgets/Theme.swift` and the text style code)
- No text styles for the whole theme yet. Only the style below it is set.

### `TextField` (`Widgets/Core/TextField.swift`, `Rendering/Boxes/RenderEditable.swift`)
- ~~Copy, paste and select-all~~ Resolved (Phase 0): `TextEditingKeys.swift` handles Cmd-A, C, X and V. The `TextField` doc comment is stale.
- Input methods (composition is drawn, but there is no full IME support).
- Blinking caret.
- Vertical (multi-line) text. The text does not wrap; it scrolls horizontally.

### `Image` (`Widgets/Core/Image.swift`, `Rendering/Boxes/RenderImage.swift`)
- ~~Decoding~~ Done for Skia (Phase 3): `SkiaImageCodec` decodes PNG, JPEG, WebP, GIF, BMP and ICO on macOS and Windows. Linux and the software backend have no decoder.
- High-quality filtering.
- ~~Repeat modes and high-quality filtering~~ Done for Skia (Phase 3). The software backend still draws one nearest-neighbour copy.

## 2. Layout boxes

### `Padding` (`Widgets/Core/Padding.swift`)
- ~~Directional insets (`EdgeInsetsDirectional`).~~ Done (Phase 1, `DirectionalPadding`).

### `SizedBox` (`Widgets/Core/SizedBox.swift`)
- ~~`SizedBox.expand` and `SizedBox.shrink` shorthands.~~ Done (Phase 1).
- A nil dimension leaves that side loose, so the child is not stretched on that side (by design). Easy to miss.

### `ConstrainedBox` (`Widgets/Core/ConstrainedBox.swift`)
- No gaps in the source. A child-less `ConstrainedBox` takes the smallest size its constraints allow, so with loose
  constraints it is 0×0. This is Flutter's behaviour, but it is easy to trip over (see `ColoredBox`).

### `Align` (`Widgets/Core/Align.swift`, `Rendering/Boxes/RenderAlign.swift`)
- Intrinsic sizes and baselines.
- It loosens the constraints for its child. A child-less `ColoredBox` inside an `Align` therefore stays 0×0. **(review)**

### `AspectRatio` (`Widgets/Core/Sizing.swift`, `Rendering/Boxes/RenderSizing.swift`)
- ~~The ratio applied after the constraints clamp the size.~~ Done (Phase 2). The ratio now holds whenever the constraints allow it.

### `FittedBox` (`Rendering/Boxes/RenderSizing.swift`)
- ~~Alignment other than centre and `scaleDown`.~~ Done (Phase 2).

### `LayoutBuilder` (`Widgets/Core/LayoutBuilder.swift`)
- No gaps found in the source comments.

### `ColoredBox` (`Widgets/Core/ColoredBox.swift`)
- A child-less box takes the smallest size its constraints allow, so under loose constraints it is invisible. This is
  Flutter's behaviour and is intentional (a golden test depends on it). **(review)**
- No stretch to the width of a parent `Column`.

### `Container` (`Widgets/Core/Container.swift`)
- ~~Gradients (linear, radial and sweep) and per-side borders~~ Done (Phase 3). Images in `BoxDecoration` are not yet supported.
- ~~Per-corner radius~~ Done (Phase 3): `BoxDecoration.cornerRadii`.
- Custom shapes. `clipShape(.circle)` is already available through `ClipOval` (Phase 3 check).
- Shadow blur may be ignored by some backends.
- ~~`foregroundDecoration`~~ Done (Phase 3). Clipping: use `clipped(...)` or `cornerRadius(...)`.
- Intrinsic sizes.
- No tests or golden images for the new alignment, margin, decoration, constraints and transform behaviour.
- Setting both `color` and `decoration.color` raises a precondition failure. It is not reported at compile time.

### `LimitedBox` (`Widgets/Core/LimitedBox.swift`)
- New in this change. Only a child-less expansion uses it. No tests yet.

## 3. Rows, columns and stacks

### `Flex`, `Row`, `Column` (`Widgets/Core/Flex.swift`, `Rendering/RenderFlex.swift`)
- ~~Main-axis and cross-axis alignment.~~ Done (Phase 1).
- ~~**No cross-axis stretch.**~~ Done (Phase 1): `crossAxisAlignment: .stretch`. **(review)**
- Overflow reporting.
- Intrinsic sizes.
- ~~Flex factors~~ Resolved (Phase 0): `Expanded(flex:)` and `Flexible` work, and the golden tests use them.

### `Expanded`, `Flexible`, `Spacer`
- Only inside a `Row`, `Column` or `Flex`. Elsewhere they have no effect (by design, documented).

### `Stack` and `Positioned` (`Widgets/Core/Stack.swift`, `Rendering/Boxes/RenderStack.swift`)
- ~~Alignment of non-positioned children and `StackFit`.~~ Done (Phase 2).

### `Wrap` (`Widgets/Core/Wrap.swift`, `Rendering/Boxes/RenderWrap.swift`)
- ~~Run and cross alignment.~~ Done (Phase 2). Intrinsic sizes are not yet.

## 4. Effects and clipping

### `Opacity`, `Transform`
- `Transform`: hit testing does not follow the transform (`HitTestResult.swift`).
- `Transform` does not change layout (by design).

### `DecoratedBox` (`Widgets/Core/Effects.swift`, `Rendering/Boxes/RenderEffects.swift`)
- ~~Gradients and per-side borders~~ Done (Phase 3). Per-side borders draw square corners.
- Shadows: `RenderEffects.swift` says not yet, and the modifiers table says the blur may be ignored. Shadows are not checked on screen.

### `ClipRect`, `ClipRRect`, `ClipPath`, `ClipOval`
- `clipShape(.circle)` is not included. A circle needs the child's size at layout time, and `ClipPath` takes a fixed path.

### `BackdropFilter`
- No gaps found in the source comments. Not checked on screen.

### `CustomPaint` (`Widgets/Core/CustomPaint.swift`, `Rendering/Boxes/RenderCustomPaint.swift`)
- No hit testing of the painter.

## 5. Gestures, pointers and cursors

### `GestureDetector` (`Widgets/Core/GestureDetector.swift`)
- Only the subset listed in its doc comment: taps, double taps, long presses, vertical drags and trackpad pinches. Horizontal drags are not listed. Not verified in Phase 0.

### `Listener` (`Widgets/Core/Listener.swift`)
- No gaps found in the source comments. Check the pointer events you need.

### `MouseRegion` (`Widgets/Core/MouseRegion.swift`)
- Hover needs the pointer to move. A pointer that stays still inside does not repeat `onEnter`.

### `Scrollbar` (`Widgets/Core/Scrollbar.swift`, `Rendering/RenderScrollbar.swift`)
- Vertical only. Horizontal bars are not implemented.
- Dragging the thumb (needs the gesture arena, E13).
- Fade-out.

### `IgnorePointer`
- No gaps found in the source comments.

## 6. Focus

### `Focus` (`Widgets/Core/Focus.swift`)
- No gaps found in the source comments beyond the `FocusNode` behaviour already documented.

### `ActivatingFocus` (`Widgets/Core/ActivatingFocus.swift`)
- No gaps found in the source comments.

## 7. Scrolling and lists

### `ScrollView`, `ListView`, `GridView` (`Widgets/Scrolling`, `Rendering/Slivers`)
- `GridView`: spacing between cells, aspect-ratio cells, per-child main-axis extents (`RenderSliverGrid.swift`).
- `GridView`: fixed-count grids only.
- `ListView`: keeping rows across a change to the list's delegate (`LazyListView`, see below).
- ~~`ListView` lazy children~~ Resolved (Phase 0): `ListView.builder` builds only the visible rows and takes a `KeepAliveCache`. Horizontal lists are still missing.

### `LazyListView`, `SliverChildBuilderDelegate` (`Widgets/Scrolling/SliverChildDelegate.swift`)
- Fixed-extent rows only.
- Keeping rows across a change to the list's delegate.

### `KeepAliveCache` (`Widgets/Scrolling`)
- Keep-alive for sliver children (`RenderSliver.swift`).

### `Slivers` (`Rendering/Slivers`)
- Slivers with sliver children (`RenderSliver.swift`).
- Keep-alive and cache-extent painting.
- Horizontal and reversed axes (`RenderViewport.swift`).
- Scroll anchors.
- `SliverToBoxAdapter`: a child that reports its size only after its parent asks (intrinsic sizes), and horizontal lists.
- `SliverPadding`: horizontal lists, and insets that change with the scroll direction.

### `Viewport` (`Rendering/Slivers/RenderViewport.swift`)
- It does not clamp `scrollOffset`. `ScrollPhysics` does that (E14-S2-T2).

### `ScrollController` (`Widgets/Scrolling`)
- No gaps found in the source comments.

## 8. Navigation and overlays

### `Navigator`, `NavigationController`, `Overlay` (`Widgets/Navigation`, `Widgets/Core`)
- Only the top route is built: popped routes lose their state. No transitions, no back-key handling, no route names (milestone dashboard, E15, Phase 0). `NavigationTests.swift` has not been run with `swift test`.

## 9. State and builders

### `StatefulWidget`-style state (`Widgets/Widget.swift`)
- User `initState` and `dispose` hooks (E5-S2-T5). Only `@State` storage is set up and released.

### `ListenableBuilder`, `ObservationBuilder`, `Builder` (`Widgets/ObservationBuilder.swift`, `Widgets/Builders.swift`)
- No gaps found in the source comments.

## 10. Inherited data

### `Theme` (`Widgets/Theme.swift`)
- Text styles and the full theme data. Only colours are provided.

### `MediaQuery` (`Widgets/Theme.swift`)
- An M1 subset: only what the runtime knows is provided. Other data is not yet provided.
- No safe area (`writing-an-app.md` section 13).

## 11. Semantics (accessibility)

### `Semantics` and the accessibility modifiers (`Widgets/Semantics`)
- No toggled or slider roles. Switches, checkboxes, radios and sliders use the button role.
- `accessibilityLabel` has no hint. `accessibilityHint` exists.
- Platform bridges on Windows and Linux (E18). Windows UI Automation is partly built; Linux is not started.

## 12. Material and Cupertino

See [widgets.md](widgets.md) for each widget's parameters.

### Material (`Packages/AdigaMaterial`)
- `Dropdown` and `Tooltip` float over content only when given an `overlay`; without one they push content down. A floating tooltip or list is not moved to fit near a window edge.
- `ContextArea` needs an `Overlay` above it.

### Cupertino (`Packages/AdigaCupertino`)
- Material has a dark colour scheme; there is no automatic switch to it from the system appearance (Cupertino follows `MediaQuery`).
- No block syntax for `CupertinoNavigationBar` children.

## 13. Modifiers

Added after phase 8, with no platform code: `onAppear`, `onDisappear`, `onChange`, `task`, `fixedSize`, `position`, `containerRelativeFrame`, `colorMultiply`, `grayscale`, `saturation`, `brightness`, `contrast`, `hueRotation`, `blur` and `foregroundStyle`. Tests are in `SwiftUIModifierTests.swift`.

Not done, and why:

- `layoutPriority`, `alignmentGuide`, overflow handling: need new flex and alignment layout features.
- `blendMode`, `mask`, `rotation3DEffect`: need new backend and picture-codec support.
- `underline`, `strikethrough`, `kerning`, `tracking`, `lineSpacing`, `truncationMode`, `minimumScaleFactor`, `monospacedDigit`: need `TextStyle` and the text layout in both backends. `textCase` and `multilineTextAlignment` need a `Text`-level change.
- `gesture` composition, `onContinuousHover`, `onSubmit`, `focusable`, `defaultFocus`, `scrollDisabled`, `scrollPosition`, `redacted`, `environment`, `onReceive`, `tag`, `preference`: not started.
- `contentShape`: `GestureDetector` is already opaque over its bounds, so only non-rectangular shapes would differ.
- `onAppear` and `onChange` actions run in a main-actor task after the build, so a test must yield before it checks.
- `blur` is not drawn by the software backend. The `ColorFilter.matrix` case in `SkiaBackend.swift` has not been compiled or run: the test harness does not build the Skia module.


From `widgets.md`, the modifiers table, and the source:

- `clipShape(.circle)` is not included (see `ClipOval` above).
- `border(_:width:)` is uniform. Per-side borders are on `DecoratedBox(sides:)`, not on the modifier yet.
- `foregroundColor`, `font`, `bold` and `italic` change only `Text` without its own style. They do not affect images or other widgets. This differs from SwiftUI.
- `expanded`, `flexible` and `positioned` only have an effect inside their parent. Behaviour elsewhere is not tested.
- `accessibilityLabel(_:)` has no hint.
- `frame(minWidth:…)` limits the size but does not force the child to fill it.

## 14. Platform and runtime

- **Platforms:** Linux is partly built (E17: Wayland host, input, clipboard; Skia raster and text through the shim, not yet checked on screen). Windows is partly built, and its text, DPI and multi-monitor behaviour are not checked. There is no web target.
- **Render view:** no device-pixel-ratio handling in the view (the runtime scales the picture instead), no multiple views, no hit-test transforms (`RenderView.swift`).
- **Pipeline:** no compositing bits, no layer tree, and no semantics in the pipeline yet (`PipelineOwner.swift`, `RenderObject.swift`).
- **Animations:** none. State changes are immediate.
- **Hot reload:** `adiga watch` restarts the app. It keeps `Codable` `@State` through the restart; `@Observable` models and other state are lost.
- **Skia backend:** saveLayer with filters, the radial and sweep shaders, and blurred shadows (per the spec). Phase 0 resolved two stale spec lines: Metal presentation exists (`SkiaMetalRenderer`, `MetalSurface.swift`), and encoded-file codecs exist (`SkiaImageCodec`). The raster cache and shader warm-up are not started.
- **Tests:** text goldens run locally only (CI skips them), and several new behaviours have no tests yet.

## Summary of the most likely problems

These are the gaps that most often break a simple layout:

1. A child-less `ColoredBox` or `ConstrainedBox` under loose constraints is 0×0. Give it a size, or use `Container` (which now expands).
2. ~~`Column` and `Row` cannot stretch children on the cross axis.~~ Fixed by `crossAxisAlignment: .stretch`.
3. `SizedBox(height:)` with no width leaves the width loose, unless the parent stretches it.
4. `TextField` copy, paste and select-all work (Phase 0). Input methods and the blinking caret do not.
5. Encoded image files decode on macOS and Windows through Skia. Linux has no decoder yet.
