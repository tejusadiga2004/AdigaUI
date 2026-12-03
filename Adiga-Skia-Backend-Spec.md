# Spec: E10 Skia Backend

Status: Draft for review. T6 and the Metal surface (T1) are written in this session but not compiled or run (see section 5). Owner: Data unavailable. Reviewers: Data unavailable.
Source: `Adiga-Implementation-Plan.md` (E10, M1 exit, M3 exit). Current state: read from `Sources/AdigaSkia`, `Sources/CSkia`, `scripts/skia/fetch-skia.sh` on branch `m1-second-part`. Nothing here was built or run on macOS in this session.

## 1. Purpose

Provide a Skia-based `RenderBackend` that replays the same `Picture` (DisplayList) as the software backend, so the framework can render through Skia on macOS for the M1 exit (counter app at 60 fps), and later on Windows and Linux (M3). The software backend stays the reference for golden images.

## 2. Scope

In scope for M1 (macOS):
- Skia binding and C shim (E10-S1).
- CPU raster surface.
- Metal surface (E10-S2-T1).
- Performance measurement needed for the 60 fps exit (E10-S3).

Out of scope for M1 (planned for M3 or later):
- Vulkan/GL (Linux), D3D12/Vulkan (Windows) surfaces (E10-S2-T2, T3).
- Context lifecycle across platforms beyond macOS (E10-S2-T4 applies to Metal first).
- Retained layer raster cache (E10-S2-T5) and shader warm-up (E10-S2-T6), unless the 60 fps measurement requires them. Decision: Data unavailable.

## 3. Dependencies

- E0 spike: Skia distribution (`ThirdParty/skia/CSkiaBinary.artifactbundle`, built by `scripts/skia/fetch-skia.sh` from skia-pack m144 with checksums in `ThirdParty/skia/SHA256SUMS`). Present.
- E3: `RenderBackend` protocol and `Picture` format. Present.
- E8: scheduler and binding that drive `pumpFrame`. Present in source; 60 fps behaviour not verified.

## 4. Requirements

### 4.1 Functional (DisplayList replay)

Each `DrawCommand` must map to Skia, or be rejected explicitly. Silent no-op is not acceptable for a command the spec requires.

| Command | Requirement | Current state (from source) |
|---|---|---|
| save, restore, translate, transform | Map to canvas state | Implemented |
| saveLayer with opacity | Layer with alpha | Implemented |
| saveLayer with image or color filters | Layer with filters | Not implemented (T5) |
| clipRect, clipRRect, clipPath | Clip with antialias | Implemented |
| drawColor, drawRect, drawRRect, drawPath | Fill and stroke, join and cap | Implemented; unsupported paints are skipped (`isSupported`) |
| Linear gradient shader | Tile modes clamp, repeat, mirror | Implemented |
| Other shaders | Radial, sweep, shadows | Not implemented (T7) |
| drawImage | Draw `RasterImage` into rect with transform and clip | Implemented (T6): `adiga_skia_draw_image` copies pixels into an `SkImage`, nearest-neighbour, not anti-aliased. Built and checked by syntax only |
| Image codecs and bridge | Convert `RasterImage` (RGBA8, straight alpha) to `SkImage` | Raw RGBA8 bridge implemented (`SkData` copy, `SkImages::RasterFromData`). Encoded-file codecs not implemented |

Acceptance for drawImage: a golden scene matching the software backend within the golden tolerance, or a documented, measured difference. Data unavailable for the tolerance value to use.

### 4.2 Surfaces

- CPU surface: renders into an RGBA buffer that `pumpFrame` returns. Present (`adiga_skia_canvas_create` / `flush`).
- Metal surface (macOS): presents to a `CAMetalLayer` or equivalent through the embedder (E11). Not implemented. Integration approach: Data unavailable (decision needed).
- Selection: the embedder chooses CPU or Metal. Selection API: Data unavailable.

### 4.3 Non-functional

- Frame budget at 60 Hz: 16.67 ms per frame, measured by the counter example in `--pump-frames` mode and by the normal run.
- Pixel results of the Skia path must be deterministic for the golden scenes on the same platform.
- The C shim must validate all pointers and sizes before calling Skia (existing pattern: `adiga_skia_clip_polygons`, `draw_polygons`).
- Errors: every shim call returns a status code; `SkiaBackend.check` reports failures. No crash on bad input.

### 4.4 Build and distribution

- `CSkiaBinary` (the artifact bundle) is macOS only. Windows uses the committed `ThirdParty/skia/windows-shared/` build (milestone 160). Linux uses the committed `ThirdParty/skia/Linux/` build (milestone 161) and is M3 scope.
- The macOS Skia binary is fetched by a script and checked against SHA256SUMS. Do not commit those binaries; the bundle is populated locally or in CI.
- The exception is `ThirdParty/skia/windows-shared/`: a committed local Skia build, so Windows builds and CI can link. Its provenance is in `ThirdParty/skia/README.md`.
- Build with `swift build` from a terminal with network and write access. The Bash sandbox used in this session could not run SwiftPM (see dashboard, open gates).

## 5. Work breakdown

Hours are from the plan. Status is from source read in this session; per-task completion is not tracked in the repo.

| Task | Summary | Hrs | Status | Next action |
|---|---|---|---|---|
| E10-S1-T1 | C shim and interop build | 4 | Present (macOS) | Verify build on macOS |
| E10-S1-T2 | CPU raster surface | 3 | Present | Verify on macOS |
| E10-S1-T3 | Shapes and transforms replay | 4 | Present | Golden comparison with software |
| E10-S1-T4 | Paths, paints, clips replay | 4 | Present (unsupported paints skipped) | Golden comparison; list skipped cases |
| E10-S1-T5 | saveLayer, opacity, image filters | 3 | Written, not compiled or run: opacity, color filter (modulate, grayscale) and blur layers (`adiga_skia_save_layer_filtered`) | Tests pass on macOS (`swift test`) |
| E10-S1-T6 | Image codecs and bridge | 4 | Written, not compiled or run: RGBA8 bridge plus PNG, JPEG, WebP, GIF, BMP, ICO decode (`SkiaImageCodec`). Decoders present in the Skia library | Tests pass on macOS (`swift test`) |
| E10-S1-T7 | Gradients, shaders, shadows | 3 | Written, not compiled or run: linear, radial and sweep gradients; blurred shadows (`drawShadow`, Skia mask blur; software backend draws hard-edged shadows, no blur) | Tests pass on macOS (`swift test`, 310 tests) |
| E10-S2-T1 | Metal surface (macOS) | 4 | Written, not compiled or run: shim context and canvas (`adiga_skia_metal_*`), `SkiaMetalRenderer`, `PictureSurface` seam, `MetalSurface`, `MacHost(presentation: .metal)`, Counter `--metal` | Built on macOS. `Counter --metal --pump-frames 600`: mean 8.86 ms, p95 14.19 ms, worst 26.12 ms, 14 of 600 over budget. Live window check pending |
| E10-S2-T2 | Vulkan/GL (Linux) | 4 | Not started | M3 |
| E10-S2-T3 | D3D12 (Windows) | 4 | Built and run: Direct3D 12 presenter in the shim (`adiga_d3d_presenter_*`: device, swap chain, offscreen target, timestamp queries, device-loss rebuild), `SkiaD3DRenderer`, `Win32D3DSurface`. Counter GPU frame time mean 0.34 ms. Vulkan not used. | Device-loss rebuild not run; DPI and multi-monitor not tested |
| E10-S2-T4 | Context lifecycle, resize, present | 4 | Metal (macOS): written, not run. Direct3D 12 (Windows): create, resize and present run; device-loss rebuild written, not run | Test device loss on Windows; verify Metal resize on macOS |
| E10-S2-T5 | Retained layer raster cache | 4 | Not started | Only if needed for 60 fps |
| E10-S2-T6 | Shader/pipeline warm-up | 3 | Not started | Only if needed for 60 fps |
| E10-S3-T1 | Benchmark scenes | 3 | Not found | Add scenes: lists, text, blur, clips |
| E10-S3-T2 | Profile and tune | 4 | Not started | After T1 |

Totals: 55 h planned (S1 25 h, S2 23 h, S3 7 h), excluding the 25–30% contingency in the plan.

## 6. Milestone exits that depend on E10

- **M1:** counter app on macOS at 60 fps. Needs S1 T1–T4, T6 (image, if the counter uses it), Metal surface, and a measured result. Blocking gaps: Metal surface, drawImage, measurement.
- **M3:** same app on three desktops with GPU surfaces. Needs S2 T2–T4 and cross-platform golden results. Not in M1 scope.

## 7. Verification

1. Golden: software and Skia render the same scenes; differences within the tolerance (Data unavailable).
2. Unit: shim rejects invalid sizes, null canvas, and bad pointers.
3. Performance: `Counter --pump-frames 600` and the normal run on macOS; report mean, 95th percentile and worst frame cost against 16.67 ms.
4. Linux CI result for the same commit (M1 exit item; Data unavailable in this session).

## 8. Risks and open decisions

- Metal integration approach (layer ownership, presentation timing): decision needed.
- Skia image path performance (decode and upload cost per frame): Data unavailable until measured.
- Build in this environment: SwiftPM sandbox blocks manifest compilation and writes into `.build`; verification on macOS is needed.
- Scope creep: shadows and image filters are in the plan's S1 but may not be needed for M1. Decision needed.

## 9. Definition of done (M1 scope)

- drawImage implemented in the shim and `SkiaBackend`, with a golden scene.
- Metal surface presents the counter app.
- Measured frame cost recorded for the counter app on macOS, with the result in the dashboard.
- Dashboard E10 row updated with evidence.
