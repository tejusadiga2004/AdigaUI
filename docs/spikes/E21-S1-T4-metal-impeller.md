# E21-S1-T4: Metal / Impeller backend spike

Status: closed. Decision: keep Skia-on-Metal. No backend was added and Impeller is not evaluated.

## What already exists

- **Metal path (macOS):** `Sources/AdigaSkia/SkiaMetalRenderer.swift` draws pictures with Skia's Metal backend
  (E10-S2-T1). It draws into a caller-owned texture on the caller's queue; `Sources/AdigaMacOS/MetalSurface.swift`
  presents the drawable. Both are macOS only.
- **Measured (from the milestone dashboard, M1 exit):** Metal counter app, 58.8 presented fps at 60 taps/s;
  frame interval mean 17.00 ms, p95 17.74 ms, worst 25.16 ms; 120 Hz display. CPU baseline mean 1.14 ms.
- **Tests:** the Metal code is not covered by `swift test` (dashboard, M1 exit note).

## What was not found

- **Impeller:** no Impeller source, binary or build target exists in the repository (`ThirdParty/` holds only
  Skia). The plan's E21-S1-T4 names it but does not say how it would be obtained.

## Options

1. **Keep Skia-on-Metal.** It already runs on macOS and meets the M1 frame target. Close T4 with this result.
2. **Evaluate Impeller.** Needs the Impeller library, its build for macOS, and a shim like the Skia one. Before any
   code: check its licence and how it would be distributed. That licence check is part of E21-S3-T4 (Legal review).
3. **Both behind `RenderBackend`.** Impeller would sit beside `SkiaBackend` as another `RenderBackend`.

## Decision

Keep Skia-on-Metal (option 1). Impeller is not evaluated, so no licence review is needed for it under this task.
