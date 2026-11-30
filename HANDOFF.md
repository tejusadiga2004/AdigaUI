# Handoff: Adiga after M1 and the E10 macOS work

For the coding agent that continues on Linux and Windows. Read [README.md](README.md) and
[AI-KNOWLEDGE.md](AI-KNOWLEDGE.md) first. This file records what is finished, what is not, and where to start.

## 1. Repository state

- **Branch:** `main`. The Windows work is merged: Direct3D 12 presentation, GPU timing, device-loss rebuild, translucent
  readback, named-key input, clipboard and cursor shapes. The CI workflow runs only when started by hand
  (`workflow_dispatch`), and its matrix includes `windows-2022`.
- **Local, not pushed:** `untrack-skia-archives` (commit `6444487`) removes the generated Skia archives from git. Push it
  only when asked.
- **Test status on macOS:** `swift test` passed with 310 tests and no failures (developer run on macOS, after the
  uncommitted changes were made). Not yet run in CI.

## 2. What is done

| Area | Status | Evidence |
|---|---|---|
| M0 | Source present; CI runs on macOS and Ubuntu | `ci.yml`, dashboard |
| M1 (counter app on macOS) | **Met under the developer's criterion** (about 58 fps or better) | Metal live run at 60 taps/s: 58.8 presented fps, frame interval mean 17.00 ms, p95 17.74 ms, worst 25.16 ms; display 120 Hz. CPU `--pump-frames 600`: mean 1.14 ms, 0 frames over budget. Metal `--pump-frames 600`: mean 8.32 ms, drawable wait dominates (7.97 ms), Skia render 0.23 ms. |
| E10-S1 (Skia binding) | Written; M1 items done; tests pass on macOS | shim, `SkiaBackend`, test suites |
| E10-S1-T5 layer filters | Written; tests pass | grayscale and modulate colour filters, blur layers |
| E10-S1-T6 image codecs | Written; tests pass | PNG, JPEG, WebP, GIF, BMP, ICO through `SkiaImageCodec`; the test PNG is hand-built |
| E10-S1-T7 gradients and shadows | Written; tests pass | radial and sweep gradients; blurred shadows (Skia); software shadows without blur |
| E10-S2-T1 Metal surface | Built and run | `SkiaMetalRenderer`, `MetalSurface`, `MacHost(presentation: .metal)` |
| E11 macOS embedder | Source present; M1 criterion met | `MacHost.swift`, `MetalSurface.swift` |
| E16 Windows embedder | Partial: runs on Windows | Counter: Direct3D 12 GPU frame time 0.34 ms, CPU path 4.9 ms per frame (dashboard, Windows measurements) |

## 3. What is not done

**E10 is not complete.** The remaining work is:

1. **Linux and Windows GPU surfaces** (E10-S2-T2, T3): Vulkan or GL on Linux; D3D12 or Vulkan on Windows. Not started.
2. **Context lifecycle on those platforms** (E10-S2-T4): Metal create, destroy and resize exist only for macOS. Resize is
   untested on Metal too.
3. **Raster cache** (E10-S2-T5) and **shader warm-up** (E10-S2-T6): not started. The plan says add them only if the frame
   budget needs them. M1 already meets its budget. Decide whether to defer them to M3.
4. **Benchmark scenes and tuning** (E10-S3-T1, T2): not started. The scenes need lists (E14) and text (E12), which are M2.
5. **Shadows and filters beyond the current set**: backdrop filters and the perspective part of transforms are not
   applied in Skia. This is a gap against the plan, not a bug.

**Other open items:**
- **M2 is not started:** E12 (text, largest, decision needed on a text stack), E13 (input and gestures, partly present),
  E14 (scrolling), E15 (navigation), E19 (testing utilities, partly present).
- **Metal path has no automated tests**, because it needs a GPU device. Test it by running `Counter` (Metal is the default on macOS).
- **Review gate:** the local review round 17 on the old branch stopped with blocking P2s (LR-100, LR-108, LR-117 to
  LR-121). The developer said to ignore the review gate for now. Do not run the review tooling unless asked.
- **Licences:** the Skia archives and their bundled ICU and HarfBuzz licences are not reviewed. The legal line is
  "Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner."

## 4. Where to start on Linux and Windows

### 4.1 Linux (E10-S2-T2, then E17)

1. **Get Skia on Linux.** The Linux x64 and arm64 zips are in `ThirdParty/skia/`
   (`Skia-m144-e2e6623374-4-linux-Release-{x64,arm64}.zip`), with checksums in `SHA256SUMS`. `scripts/skia/fetch-skia.sh`
   only builds macOS slices. Extend it to build `libSkiaAll.a` for Linux. The macOS step uses `libtool`; Linux needs an
   equivalent (for example `ar` over the Skia objects). Confirm the layout inside the zip first. Data unavailable until
   someone unpacks it.
2. **Extend the artifact bundle** (`ThirdParty/skia/CSkiaBinary.artifactbundle/CSkiaBinary/`) with `linux-x86_64` (or the
   arch name the bundle uses) and its `info.json` entry. Keep the same header tree.
3. **Package.swift:** the `CSkia` target and `CSkiaBinary` are macOS-only today (`condition: .when(platforms: [.macOS])`).
   Add Linux conditions and the system libraries that Skia needs on Linux (the required list depends on the Skia build
   flags; Data unavailable until checked against the archive's build config). Keep `AdigaSkia` buildable without Skia on
   platforms where it is not linked.
4. **C shim:** `Sources/CSkia/adiga_skia.cpp` is gated on `__APPLE__`. The raster canvas code is portable, so use a
   Skia-enabled guard (for example `#if defined(ADIGA_SKIA_ENABLED)`, set by the build), and keep the non-enabled stubs.
   Add GL or Vulkan functions next to the Metal ones (`adiga_skia_metal_context_create` and
   `adiga_skia_metal_canvas_create` are the pattern). Keep the header as the contract, and keep the flush rule: GPU
   canvases submit without reading back.
5. **Swift:** `SkiaBackend` and `SkiaImageCodec` are `#if os(macOS)`. Widen the guards only where the code is portable.
   `SkiaMetalRenderer` is the pattern for a GPU renderer: it draws a `Picture` into a caller-owned target and does not
   present.
6. **Embedder (E17):** a Linux `PlatformHost` (Wayland first, X11 fallback per the plan, E17-S1 and S2). It implements
   `PlatformHost`, `VsyncSource` and `RunLoop` from `AdigaPlatform`, and it provides a `RenderSurface` (CPU first, via
   shared memory) and then a `PictureSurface` (GPU). Model it on `Sources/AdigaMacOS/MacHost.swift` and
   `MetalSurface.swift`. Pick the toolkit (Wayland or X11) and the GPU API (Vulkan or GL) with the developer first; these
   are decisions, not defaults.
7. **CI:** `ubuntu-24.04` already runs `swift build` and `swift test` without Skia. After step 1 to 5, the Linux job can run
   `scripts/skia/fetch-skia.sh` on Linux as well, with the Linux slice.

### 4.2 Windows (E10-S2-T3, E16, E22): done, with gaps

Done:
1. **Testing link:** `Package.swift` links swift-testing only on macOS and Linux. Windows uses the toolchain's Testing
   library. CI runs Windows with `windows-2022`.
2. **Skia:** `ThirdParty/skia/windows-shared/` is a committed local build with Direct3D 12 and SkParagraph enabled (see its
   README and `ThirdParty/skia/patches/`). SkParagraph is exported with a local patch to the Skia checkout.
3. **GPU API:** Direct3D 12 is the default presentation (`adiga_d3d_presenter_*` in the shim, `SkiaD3DRenderer`,
   `Win32D3DSurface`). Vulkan is not built.
4. **Embedder (E16):** `Sources/AdigaWin32`: window, vsync, mouse, named keys, plain-text clipboard, cursor shapes and
   regions, Direct3D 12 or CPU presentation. Checked on screen: text drawing (SkParagraph via DirectWrite), typed text
   (`WM_CHAR`), IME committed text (code written, input method not installed for the on-screen check), DPI changes with the
   window kept at its logical size (200% and 100% monitors), resize, the device-loss rebuild (Counter with
   `--simulate-device-loss`), and theme changes while running (`WM_SETTINGCHANGE`).
5. **Multi-window (E22):** each click on "Open another window" opens one window, and each window keeps its own title and
   responds independently. Checked with real mouse clicks on screen.
6. **Todo app:** `TodoDemo` runs on Windows through `runApp(_:config:)`. Typing into the field is covered by an in-process
   test and was checked on screen.

Open:
- IME on-screen check (composition display and candidate placement): needs a Japanese or Chinese input method installed.
- Locale change (`intl` setting broadcast): not checked. Deferred.
- Buttons do not respond to the keyboard (no Enter or Space activation). This is an E13 gap and applies on macOS too.
- Multi-monitor moves between monitors with different DPI are checked; a DPI change while the window is being dragged is not.
- Windows CI release job (`ci.yml`) has not run.
- `scripts/skia/fetch-skia.sh` builds macOS only. Windows uses the committed `windows-shared/` instead.

### 4.3 Verification for each platform

- The golden suite (`swift test`) must pass with the software backend on every platform.
- Skia-vs-software tests (`SkiaDrawImageTests`, `SkiaShadowTests`, `SkiaGradientsAndLayersTests`) must pass on each
  platform that links Skia. Where Skia's blur or mask filter gives different pixels, keep the tolerance and say why in
  the test.
- Counter app: frame cost (`--pump-frames`) and presented frame rate (`--seconds` with `--taps-per-second`) on that
  platform, recorded in the dashboard. The M3 exit is the same app on three desktops (plan §M3).

## 5. Decisions the developer still needs to make

- Whether E10 counts as complete for M1 scope now, with S2 Linux and Windows, S3, and the cache and warm-up deferred to
  M2 or M3 (see the last recommendation in the conversation; the dashboard shows E10 as Partial).
- Linux GPU API (Vulkan or GL) and embedder toolkit (Wayland or X11 first).
- Windows GPU API (D3D12 or Vulkan).
- Whether the raster cache and shader warm-up are needed at all.
- Text stack for E12 (Skia's text stack from the bundle, or a different approach).

## 6. Do not change without asking

- The C shim API in `adiga_skia.h` is a contract. Add functions; do not change existing signatures. The
  `adiga_skia_paint` struct is shared with Swift; append new fields only.
- `PictureCodec` tags: add new tags at the end. Tags 12 and 13 are in use.
- Goldens: do not regenerate them to make a test pass. Investigate the difference first.
- The M1 criterion (about 58 fps or better) is the developer's decision. Do not change the dashboard's M1 status without
  the developer.
