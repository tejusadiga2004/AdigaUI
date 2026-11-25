# Adiga

A Swift-native, Flutter-style declarative UI framework for desktop. Adiga draws every pixel itself through its own
rendering pipeline (no native widgets), with a software reference backend and a Skia backend.

## Status

- **M0** (coloured rectangles to PNG, CI): source present.
- **M1** (counter app on macOS, 60 fps): met on macOS under the developer's acceptance criterion
  (about 58 fps or better). Measured results are in [Adiga-Milestone-Dashboard.md](Adiga-Milestone-Dashboard.md).
- **M2** (todo app, golden suite): not started. Epics E12, E14, E15 not started; E13 partial.
- **M3** (same app on three desktops): not complete. Windows: the Win32 embedder runs Counter with Direct3D 12 presentation,
  mouse and named-key input, the clipboard and cursor shapes (E16 partial; DPI and multi-monitor untested). The Linux
  embedder and its GPU surface are not started.

The status of each epic, with evidence, is in [Adiga-Milestone-Dashboard.md](Adiga-Milestone-Dashboard.md).
The Skia backend's status and open items are in [Adiga-Skia-Backend-Spec.md](Adiga-Skia-Backend-Spec.md).

## Documents

| Document | Purpose |
|---|---|
| [Adiga-Design.md](Adiga-Design.md) | Architecture and design decisions (v0.1 draft). |
| [Adiga-Implementation-Plan.md](Adiga-Implementation-Plan.md) | Epics, stories, tasks, milestones. Task IDs are `E<epic>-S<story>-T<task>`. |
| [Adiga-Milestone-Dashboard.md](Adiga-Milestone-Dashboard.md) | Milestone and epic status, with evidence and measured results. |
| [Adiga-Skia-Backend-Spec.md](Adiga-Skia-Backend-Spec.md) | Spec and status of the E10 Skia backend. |
| [HANDOFF.md](HANDOFF.md) | Work done so far and the next steps for the Linux and Windows work. |
| [AI-KNOWLEDGE.md](AI-KNOWLEDGE.md) | Notes for coding agents: conventions, constraints and known pitfalls. |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Setup, dependencies, layering rules and coding conventions. |
| `docs/decisions/` | Architecture decision records. |

## Layout

```
Sources/
  AdigaFoundation/   geometry, colour, listenables, diagnostics, clock, scheduling
  AdigaGraphics/     paint, path, Picture (display list), canvas, images, codec, filters
  AdigaRenderer/     RenderBackend, RenderSurface, PictureSurface, framebuffers
  AdigaSoftware/     CPU reference rasterizer (source of golden images)
  AdigaPlatform/     PlatformHost, VsyncSource, platform events
  AdigaTesting/      headless host, golden tests
  AdigaFramework/    widgets, elements, render objects, state, scheduling, runApp
  AdigaSkia/         Skia backend, Metal and Direct3D 12 renderers, image codec (macOS and Windows)
  CSkia/             C shim over Skia (plain C API, no Skia types in Swift)
  AdigaMacOS/        macOS embedder (window, display link, CALayer and CAMetalLayer)
  AdigaWin32/        Windows embedder (window, vsync, input, clipboard, cursors, Direct3D 12 or CPU presentation)
Examples/Counter/    M1 counter app (CounterApp)
Tests/               one test target per module, plus golden images
ThirdParty/skia/     prebuilt Skia archives and the macOS artifact bundle (generated, not committed); windows-shared/ is a
                     committed local Skia build for Windows (see ThirdParty/skia/README.md)
scripts/skia/        fetch-skia.sh: downloads and verifies Skia, builds the artifact bundle (macOS only)
```

## Requirements

- Swift 6.4.2 (see `.github/workflows/ci.yml`).
- macOS 15 or later for the macOS build. Linux is built and tested by CI without Skia.
- Windows 11 with the Swift 6.4.2 toolchain. The Skia DLLs in `ThirdParty/skia/windows-shared/bin` must be on `PATH` to
  run Counter or the tests. CI adds that folder with `GITHUB_PATH`.
- The Skia artifact bundle is generated: run `sh scripts/skia/fetch-skia.sh` before building the Skia targets on macOS.

## Build and test

```sh
git config core.hooksPath scripts/hooks   # swift-format pre-commit check
swift build
swift test
swift build -c release --product Counter  # macOS: the M1 counter app
.build/release/Counter                    # Metal presentation (default)
.build/release/Counter --cpu              # CPU presentation (optional)
.build/release/Counter --pump-frames 600  # frame-cost report
```

On Windows, put the Skia DLLs on `PATH` first:

```powershell
$env:PATH = "$PWD\ThirdParty\skia\windows-shared\bin;$env:PATH"
swift build --product Counter
.\.build\debug\Counter.exe                # Direct3D 12 presentation (default)
.\.build\debug\Counter.exe --cpu          # CPU presentation (optional)
```

The Counter flags are documented in `Examples/Counter/main.swift`: `--cpu`, `--cursor-demo`, `--pump-frames N`, `--seconds S`,
`--taps-per-second T`.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AI-KNOWLEDGE.md](AI-KNOWLEDGE.md) before changing code. Task IDs go in
commit messages.

## Licence and third-party notices

See [LICENSE](LICENSE), [NOTICE](NOTICE) and [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md). The Skia licence
review for the bundled archives is not complete.
Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
