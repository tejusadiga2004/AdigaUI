# Adiga — Linux Support Plan (v0.1 Draft)

Companion to [Adiga-Implementation-Plan.md](Adiga-Implementation-Plan.md), [HANDOFF.md](HANDOFF.md) §4.1 and
[Adiga-Design.md](Adiga-Design.md) §9. It breaks the Linux work into milestones, epics, stories and tasks. Task IDs
that already exist in the implementation plan are reused. Tasks marked **(new)** are added here and need to be copied
into the main plan when accepted.

## Conventions

- Hours follow the implementation plan: each task is 1–4 hours of one engineer's focused work. Hours marked **(new)**
  are estimates and are not validated.
- Add 25–30% contingency on top of totals (same assumption as the main plan).
- Definition of done: code, tests and doc comments, with CI green on `ubuntu-24.04`.

## Decisions to make first

These gate the rest of the plan. Record each answer in `Adiga-Design.md` §21.

| ID | Decision | Default in the plan | Recommendation |
|---|---|---|---|
| L0-D1 | Windowing system for the first host | Wayland (E17-S1), X11 as fallback (E17-S2) | Wayland first. X11 is only needed for systems without a Wayland session. |
| L0-D2 | GPU API | Vulkan or GL (E10-S2-T2) | **Decided by developer: Vulkan first, GL as fallback.** Confirm the Linux Skia zip includes Vulkan (E0-S3-T6). If it does not, GL through EGL is the fallback. |
| L0-D3 | Does the raster cache (E10-S2-T5) and shader warm-up (E10-S2-T6) belong to M3? | Deferred, "only if the frame budget needs them" | Defer. M1 already meets its budget on macOS. |
| L0-D4 | Does Linux need the CPU path first? | CPU surface via shared memory (E17-S1-T11, new) | Yes. It is the quickest way to a running Counter app on Linux. |

**L0-T1 (new), 2h: Write the decision record** for L0-D1 to L0-D4 in `Adiga-Design.md` §21.

---

## Milestone structure

Linux work sits in **M3** ("same app on three desktops"). It is split into four checkpoints so the team can see
progress before the GPU path is done.

| Checkpoint | Goal | Exit check |
|---|---|---|
| **L-A Build** | Skia builds and links on Linux. CI builds with Skia. | `swift build` and `swift test` pass on `ubuntu-24.04` with `ADIGA_SKIA_ENABLED`. |
| **L-B CPU run** | Counter and TodoDemo run on Wayland with the software or CPU Skia path. | Counter responds to clicks and keys under GNOME and one wlroots compositor. |
| **L-C GPU run** | Counter runs on the GPU path with presented fps recorded. | Presented fps measured with `--seconds 10 --taps-per-second 60`, recorded in the dashboard. **Blocked:** no GPU machine is available (only a VM or no GPU). A VM gives the CPU path only. Start L-C once a GPU machine is available. |
| **L-D Complete** | Text, clipboard, IME, cursor, accessibility, packaging all done. | M3 exit for Linux: the same app on three desktops, with goldens passing on Linux. |

X11 (E17-S2) and Linux multi-window (E22-S1-T7) are **optional** and sit outside the checkpoints.

---

## Epic summary

| Epic | Name | Status today | Mandatory hours | Notes |
|---|---|---|---|---|
| E0 | Project setup & Skia spike | Partial (CI done, Skia not) | 11 | Skia Linux build and CI |
| E10 | Skia backend | Not started on Linux | 23 | Shim, package, GPU surface |
| E12 | Text & fonts | Partial on Linux: text measured and drawn (S2-T7, S2-T8 partly done) | 6 | Goldens for text on Linux still open |
| E17 | Linux embedder (Wayland) | Not started | 53 | Host, input, clipboard, IME, CPU and GPU runs, integration |
| E18 | Accessibility (AT-SPI) | Not started | 8 | Only S2-T5 and T6 |
| E19 | Tooling (CLI packaging) | Partial | 3 | `adiga build` on Linux |
| E21 | Release | Not started | 6 | Packaging and install docs |
| **Mandatory total** | | | **110** | Excludes the L0 decision record |
| L0-T1 | Decision record | | 2 | Do first |
| E17-S2 | X11 fallback (optional) | Not started | 13 | |
| E22-S1-T7 | Linux multi-window (optional) | Not started | 4 | |
| **Total with optional** | | | **129** | Add 25–30% contingency |

Mandatory total plus the decision record = **112 hours**, about 3 engineer-weeks before contingency.

---

## Detailed breakdown

### Checkpoint L-A: Build

#### E0 — Project setup & Skia spike (milestone M0 task, reopened for Linux)

**E0-S3 Spike: Skia build & distribution (Linux parts)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E0-S3-T3 | Build Skia on Linux: **milestone 161**, from the local build now committed in `ThirdParty/skia/Linux/` (the m144 zips are not used on Linux) | 4 | Partly done (libraries and headers copied; compile and test not yet run) |
| E0-S3-T6 | **(new)** Verify the Linux build: check `ThirdParty/skia/Linux/` against its source build, record build flags (`args.gn`: Vulkan and GL on) and the compiled backends | 2 | Partly done (flags recorded; Vulkan present in the 161 build, GL present) |
| E0-S3-T7 | **(new)** List the system libraries the Linux Skia archive needs (fontconfig, freetype, etc.) | 2 | Not started |

**E0-S2 CI matrix (Linux)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E0-S2-T3 | CI pipeline for Linux (build + test, without Skia) | 3 | **Done** (passed on `ubuntu-24.04`, per HANDOFF) |
| E0-S2-T7 | **(new)** Add the Linux Skia slice to CI (`fetch-skia.sh` on Linux, then build and test with Skia) | 3 | Not started |

#### E10 — Skia backend (Linux parts)

**E10-S1 Skia binding (Linux)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E10-S1-T8 | **(new)** `adiga_skia.cpp`: replace the `__APPLE__` gate with `ADIGA_SKIA_ENABLED`, keep the stubs when Skia is off | 3 | Not started |
| E10-S1-T9 | **(new)** Widen `#if os(macOS)` in `SkiaBackend` and `SkiaImageCodec` where the code is portable | 2 | Not started |
| E10-S1-T10 | **(new)** `Package.swift`: Linux conditions for `CSkia` and `CSkiaBinary`, link the system libraries from E0-S3-T7 | 3 | Not started |
| E10-S1-T11 | **(new)** Artifact bundle: add `linux-x86_64` (and arm64 if wanted) with `info.json`; teach `fetch-skia.sh` the Linux path (`ar` in place of `libtool`) | 4 | Not started |

**E10-S2 GPU surface (Linux)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E10-S2-T2 | Vulkan or GL surface on Linux (EGL context, pattern of `adiga_skia_metal_context_create`) | 4 | Not started |
| E10-S2-T7 | **(new)** Linux GPU renderer: draws a `Picture` into a caller-owned target and does not present, like `SkiaMetalRenderer`; keeps the no-readback flush rule | 3 | Not started |
| E10-S2-T4 | Context lifecycle, resize and present (Linux part) | 4 | Not started |

Deferred (L0-D3): E10-S2-T5, E10-S2-T6.

**E10-S3 Performance (Linux)**: E10-S3-T1 and T2 are blocked on lists and text (E14, E12). Add them to the Linux
benchmark run at checkpoint L-C.

### Checkpoint L-B: CPU run

#### E17 — Linux embedder (Wayland)

**E17-S1 Wayland host** (existing tasks, from the implementation plan)

| ID | Task | Hrs | Status |
|---|---|---|---|
| E17-S1-T1 | Wayland connection and registry | 4 | Not started |
| E17-S1-T2 | xdg-shell window | 4 | Not started |
| E17-S1-T11 | **(new)** Shared-memory CPU `RenderSurface` (`wl_shm`), used before the GPU path | 4 | Not started |
| E17-S1-T12 | **(new)** `RunLoop` integration: post to the UI thread from the Wayland event fd; timers | 3 | Not started |
| E17-S1-T13 | **(new)** Live-resize coalescing (reuse `ResizeCoalescer`); window close and lifecycle events | 2 | Not started |
| E17-S1-T4 | Frame-callback vsync | 3 | Not started |
| E17-S1-T5 | Seat: pointer input | 4 | Not started |
| E17-S1-T6 | Seat: keyboard (xkbcommon) | 3 | Not started |
| E17-S1-T7 | Fractional scale and DPI | 3 | Not started |
| E17-S1-T8 | Clipboard (data-device) | 3 | Not started |
| E17-S1-T9 | Cursor theme | 3 | Not started |
| E17-S1-T10 | IME (text-input-v3) | 4 | Not started |
| E17-S1-T3 | EGL/Vulkan surface on `wl_surface` (GPU; moved to checkpoint L-C) | 4 | Not started |

**E17-S3 Linux integration (new story)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E17-S3-T1 | **(new)** Counter and TodoDemo on Wayland, CPU path, GNOME and one wlroots compositor (sway or Hyprland); record results | 2 | Not started |
| E17-S3-T2 | **(new)** Keyboard activation check for buttons (Enter and Space), shared gap with E13 | 2 | Not started |
| E17-S3-T3 | **(new)** Test matrix: fractional scale 100%, 150%, 200%; resize; window close; theme change | 3 | Not started |

#### E12 — Text & fonts (Linux parts)

| ID | Task | Hrs | Status |
|---|---|---|---|
| E12-S2-T7 | System fonts: fontconfig (`SkFontMgr` fontconfig, confirmed by E0-S3-T7) | 3 | Done: `SkFontMgr_New_FontConfig` with a FreeType scanner in the text section of `adiga_skia.cpp` |
| E12-S2-T8 | **(new)** SkParagraph text on Linux: measure and draw, and golden baselines for the text tests (baselines depend on the font manager) | 3 | Partly done: the 7 `SkiaTextTests` pass on Linux (measure, wrap, caret, glyph drawing, line limit). Golden baselines not recorded; on-screen text not checked |

#### E19 — Tooling (Linux parts)

| ID | Task | Hrs | Status |
|---|---|---|---|
| E19-S2-T3 | `adiga build <product>` on Linux: copy `.so` libraries and `icudtl.dat`, set `rpath` (existing task, Linux part) | 2 | Not started |
| E19-S2-T6 | **(new)** `adiga doctor` checks for Linux: Wayland session, fontconfig, required system libraries | 1 | Not started |

### Checkpoint L-C: GPU run

#### E17-S1 (continued)

Included above: E17-S1-T3.

**Checkpoint task (new)**: E17-S3-T4, **(new)** 2h: Counter on the GPU path, with presented fps recorded at 60 taps
per second (same measurement as macOS and Windows, see the dashboard).

### Checkpoint L-D: Complete

#### E18 — Accessibility (Linux)

**E18-S2 Platform bridges (Linux)**

| ID | Task | Hrs | Status |
|---|---|---|---|
| E18-S2-T5 | Linux AT-SPI: tree export | 4 | Not started |
| E18-S2-T6 | Linux AT-SPI: actions and focus | 4 | Not started |

Test with Orca on GNOME. The E18-S1 semantics core is already done on macOS and Windows.

#### E21 — Release (Linux parts)

| ID | Task | Hrs | Status |
|---|---|---|---|
| E21-S3-T3 | Linux packaging (AppImage and deb) | 4 | Not started |
| E21-S3-T6 | **(new)** Linux install script or instructions, parallel to `install.sh` on macOS and `install.ps1` on Windows | 2 | Not started |

#### Optional

**E17-S2 X11 fallback host** (existing tasks, 13h): E17-S2-T1 window and surface (4), E17-S2-T2 input events (4),
E17-S2-T3 vsync via Present (3), E17-S2-T4 system info and settings (2). Start only if an X11-only system needs support.

**E22-S1-T7 Linux multi-window embedder** (existing, 4h): start after E22-S1-T1 to T3 are done on macOS.

---

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| The Linux Skia zips lack the GPU backend we need (GL or Vulkan) | Blocks checkpoint L-C | E0-S3-T6 runs first. If missing, rebuild Skia with that backend, which adds time to E0-S3-T1 style work. |
| Missing system libraries in the Skia archive | Link failures | E0-S3-T7 lists them before E10-S1-T10. |
| Compositor differences (GNOME vs wlroots) | Input and scale bugs | E17-S3-T3 test matrix. |
| Font differences change text golden baselines | False golden failures | E12-S2-T8 records baselines per platform, like the macOS baselines. |
| No AT-SPI test machine | E18-S2 blocked | Use a GNOME VM in CI or on a developer machine. |

## Resolved decisions (developer answers)

1. **Scope:** Ubuntu 24.04, x86_64 only. arm64 and other distributions are out of scope for M3.
2. **Windowing:** Wayland first. X11 (E17-S2) is optional and stays out of the mandatory total.
3. **GPU API:** Vulkan first, GL as fallback. Vulkan needs more shim and renderer work than GL, so E10-S2-T2 and E10-S2-T7 may take longer than their 4h and 3h estimates. Re-estimate after E0-S3-T6.
4. **Hardware:** no Linux GPU machine is available, only a VM or no GPU. Checkpoint L-C is blocked until one is found. Checkpoints L-A and L-B can proceed in a VM.
5. **Skia version:** Linux uses **Skia milestone 161**, not the m144 pinned for macOS. The 161 libraries are a local build in `ThirdParty/skia/Linux/` (copied from `~/Workspace/skia/out/Shared`). The shim's `SK_MILESTONE >= 160` branch applies. Compile and tests on Linux come first. Other platforms keep their versions (macOS m144, Windows m160).

## Open items

- Confirm the Linux Skia zip includes the Vulkan backend (E0-S3-T6). This determines whether Vulkan is possible without a rebuild.
- Find a GPU machine for L-C. Until then, the GPU path cannot be measured on Linux.
