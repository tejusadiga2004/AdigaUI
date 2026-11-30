# AI Knowledge: Adiga

Notes for coding agents working in this repository. Read this with [README.md](README.md), [HANDOFF.md](HANDOFF.md),
[CONTRIBUTING.md](CONTRIBUTING.md) and [Adiga-Design.md](Adiga-Design.md). Facts here were true at HEAD `d81c944`
plus the uncommitted changes listed in HANDOFF.md. Re-check before relying on them.

## 1. Architecture in one page

- **Pipeline.** `runApp(widget, host:, surface:, backend:)` mounts the widget tree. Each frame: build (elements),
  layout (render objects, `BoxConstraints`), paint (`Canvas` records a `Picture`), then the backend rasterises it.
- **Display list.** `Picture` is an immutable array of `DrawCommand`. Commands: `save`, `restore`, `translate`,
  `transform`, `clipRect`, `clipRRect`, `clipPath`, `drawColor`, `drawRect`, `drawRRect`, `drawPath`, `drawImage`,
  `drawShadow`, `saveLayer(LayerEffects)`. Codec tags are in `PictureCodec.swift` (tag 12 = drawImage, 13 = drawShadow).
- **Backends.** `RenderBackend.render(_:into:)` writes into a `Framebuffer` (RGBA8, straight alpha, top-left origin).
  `SoftwareBackend` is the reference and the source of golden images. `SkiaBackend` is macOS only.
- **Surfaces.** `RenderSurface.present(_:)` takes a `Framebuffer` (CPU path). `PictureSurface` takes the `Picture`
  directly (GPU path): `AppRuntime` checks `surface as? any PictureSurface` and skips the software rasteriser.
  `pumpFrame()` returns `nil` for picture surfaces.
- **Hosts.** `PlatformHost` (`AdigaPlatform`) supplies input events, `VsyncSource`, `RunLoop`, `systemInfo`.
  The macOS host is `MacHost` (`Sources/AdigaMacOS/MacHost.swift`): an `NSWindow`, a `CADisplayLink`, and either a
  `CALayer` (`MacSurface`, CPU) or a `CAMetalLayer` (`MetalSurface`, `presentation: .metal`).
- **Skia boundary.** Swift never imports Skia types. Everything goes through the C shim `Sources/CSkia/include/adiga_skia.h`
  (plain C, ADR 0001). The shim's canvas struct (`adiga_skia_canvas`) and the Metal context live in
  `Sources/CSkia/adiga_skia.cpp` inside `#if defined(__APPLE__)`.

## 2. Build, test and tools

- Build: `swift build`. Test: `swift test`. CI: `.github/workflows/ci.yml` runs `swift build` and `swift test` on
  `macos-15` and `ubuntu-24.04`. Windows is disabled there (the Testing product does not link against
  FoundationEssentials on Windows; see the comment in `ci.yml`).
- The Skia bundle is generated and gitignored. macOS CI runs `sh scripts/skia/fetch-skia.sh` first.
  `fetch-skia.sh` builds only macOS slices (`macos-arm64`, `macos-x64`). Linux and Windows archives are downloaded
  into `ThirdParty/skia/` but nothing packages them.
- Formatting: `xcrun swift-format lint --strict <files>`. The pre-commit hook is in `scripts/hooks/pre-commit`
  (enable with `git config core.hooksPath scripts/hooks`). In some sandboxes `xcrun` cannot write its cache; the
  toolchain binary works directly:
  `/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-format lint --strict <files>`.
- Goldens: `Golden.check` compares against `Tests/*/Goldens/*.rgba`. Regenerate only locally with
  `ADIGA_UPDATE_GOLDENS=1`. CI sets `ADIGA_UPDATE_GOLDENS=0`. Failures write `Goldens/_failures/`.
- C shim checks without the full build (macOS):
  `/Library/Developer/CommandLineTools/usr/bin/clang++ -std=c++17 -fsyntax-only -D__APPLE__ -isysroot /Library/Developer/CommandLineTools/SDKs/MacOSX27.sdk -I ThirdParty/skia/CSkiaBinary.artifactbundle/CSkiaBinary -I ThirdParty/skia/CSkiaBinary.artifactbundle/CSkiaBinary/include -I Sources/CSkia/include Sources/CSkia/adiga_skia.cpp`
  (adjust the SDK path to the installed SDK). Plain `clang++` may fail on `<cmath>` without `-isysroot`.

## 3. Conventions

- Swift 6 strict concurrency. UI and runtime types are `@MainActor`. Surfaces that touch AppKit or Metal are main-thread
  only and marked `@unchecked Sendable` with a comment.
- Core modules (`AdigaFoundation`, `AdigaGraphics`, `AdigaRenderer`, `AdigaSoftware`, `AdigaFramework`) must not import
  AppKit, UIKit, CoreGraphics, Combine or SwiftUI. Use `FoundationEssentials` (see `CONTRIBUTING.md`).
- Platform code sits behind `#if canImport(AppKit)`, `#if os(macOS)` or `#if defined(__APPLE__)`. Non-Apple branches of
  the C shim are stubs that return `-1` (or `NULL`), with `(void)` casts for unused parameters.
- Shim functions return `0` on success and `-1` on failure. Validate every pointer and size in C before calling Skia.
  Overflow checks use 64-bit arithmetic (see `adiga_skia_codec.cpp`, `adiga_skia_draw_image`).
- Commit messages carry the task IDs (`E10-S2-T1`). Commit only when asked.
- Tests use Swift Testing (`@Test`, `#expect`, `Issue.record`, `@Suite`). Each module has its own test target.
- Docs: keep the dashboard and the spec in step with code. Mark anything not compiled or not run as such.

## 4. Pitfalls (each one has bitten us)

- **`Picture` is ambiguous in files that import AppKit.** Quickdraw's `Picture` shadows `AdigaGraphics.Picture`.
  Write `AdigaGraphics.Picture` there.
- **`Color` needs `import AdigaFoundation`.** It is defined in `AdigaFoundation`, not `AdigaGraphics`.
- **Skia's Metal backend needs the Metal framework linked.** `libSkiaAll.a` references Objective-C Metal classes. The
  `CSkia` target in `Package.swift` links `Metal` on macOS. Without it the test binary fails to link (the app binary
  works only because `AdigaMacOS` imports Metal).
- **`Goldens` must be excluded from test targets** (`exclude: ["Goldens"]` in `Package.swift`), or SwiftPM warns about
  unhandled files.
- **The Skia `adiga_skia_paint` struct is ABI shared with Swift.** Fields were appended for radial and sweep gradients.
  Add new fields at the end, and update `SkiaBackend.withCPaint` and the header together.
- **Sweep gradient angles.** The contract is radians. Skia's `MakeSweep` takes degrees. The shim converts.
- **Software backend limits are deliberate.** Image filters, backdrop filters and shadow blur are not applied in the
  software backend. Skia applies blur. Do not write parity tests that require the software backend to blur.
- **`drawImage` and `drawShadow` in Skia use nearest-neighbour or Skia's mask filter.** The software backend draws
  images nearest-neighbour and shadows without blur.
- **Metal `present` is not CPU-rasterised.** `MetalSurface.present(_ framebuffer:)` does nothing. The picture path is
  the only path for Metal. `Counter` (Metal by default) relies on it.
- **`swift test` is the only full check.** SwiftPM cannot run inside some sandboxes (the manifest sandbox and
  xcbuild writes into `.build` are blocked). Run it in a normal terminal.
- **The `zsh` shell globs `--include=*.swift`.** Quote the pattern or use `find`.
- **Frame cost in `--pump-frames` mode includes display pacing for Metal.** `nextDrawable()` blocks while the display
  frees a drawable. Use `--seconds` with `--taps-per-second` to measure presented frame rate.
- **`swift-format` line length is 120** (`.swift-format`), not 100.

## 5. Where things are

| Need | Look at |
|---|---|
| Draw command model | `Sources/AdigaGraphics/Canvas.swift` |
| Codec (binary format) | `Sources/AdigaGraphics/PictureCodec.swift` |
| Filters, shaders, shadows | `Sources/AdigaGraphics/Effects.swift` |
| CPU rasteriser | `Sources/AdigaSoftware/SoftwareBackend.swift`, `Rasterizer.swift` |
| Runtime and frame loop | `Sources/AdigaFramework/App/AppRuntime.swift` |
| Render objects | `Sources/AdigaFramework/Rendering/` |
| Widgets | `Sources/AdigaFramework/Widgets/Core/` |
| Skia backend | `Sources/AdigaSkia/SkiaBackend.swift` |
| Skia Metal renderer | `Sources/AdigaSkia/SkiaMetalRenderer.swift` |
| Skia image codec | `Sources/AdigaSkia/SkiaImageCodec.swift` |
| C shim API | `Sources/CSkia/include/adiga_skia.h` |
| C shim implementation | `Sources/CSkia/adiga_skia.cpp`, `adiga_skia_codec.cpp` |
| macOS host and surfaces | `Sources/AdigaMacOS/MacHost.swift`, `MetalSurface.swift` |
| M1 counter app | `Examples/Counter/main.swift` |
| Platform protocols | `Sources/AdigaPlatform/`, `Sources/AdigaRenderer/Surface.swift` |
| Golden helpers | `Sources/AdigaTesting/` |
| Release packaging, installers | `scripts/repo.py` (`stage_prebuilt_framework`), `installer/install.ps1`, `installer/install.sh` |
| Generated app manifest | `Tools/AdigaDevTools/ProjectTemplate.swift` |
| CLI source selection | `Tools/AdigaCLI/main.swift`, `ProjectTemplate.installedFramework` |

## 6. Working agreements with the developer

- Do not commit or push unless asked. Do not create PRs without an explicit request.
- Do not run the review tooling (`local-code-review`, `create-reviewed-pr`) unless asked.
- Do not edit `.claude/` settings or skill files, and do not change sandbox settings.
- Anything outward-facing or hard to reverse needs confirmation first.
- Redact secrets and personal data. Do not paste them into requests to outside services.
- Organisation rule: legal text carries "Draft only. Review required by Legal, Compliance, or relevant Omnissa control
  owner."

## 7. Two products: the developer repo and the customer bundle

- **Developer repo (this repository).** Source code for the framework, the `adiga` CLI and the installer scripts.
  `scripts/repo.py` builds everything: `build` (programs into `build/`), `test`, `release` (the zip and checksum in
  `dist/`), `clean`, `install-swift`. CI runs it through `ci.yml` (manual trigger only, `macos-15` and `windows-2022`).
- **Customer bundle (the zip from `repo.py release`).** No source code. Contents: `bin/adiga` (the CLI, built from the
  source tree), `runtime/` (Skia DLLs and `icudtl.dat` on Windows), `framework/` (`adiga.json`, `lib/` with static
  libraries and Skia import libraries, `modules/` with Swift module interfaces and C module maps), `docs/`, licence files,
  `VERSION.txt`, and `install.ps1` or `install.sh`.
- **Customer flow.** The customer unzips the bundle and runs the installer. It copies the bundle to `~/.adiga` (Windows
  and macOS), sets `ADIGA_HOME` and `PATH`, and checks for Swift. The customer then runs `adiga create MyApp`. The CLI
  finds the installed framework next to its own executable (`../framework/adiga.json`), never from the current folder.
  The generated `Package.swift` reads `ADIGA_HOME` and links the bundle's libraries directly, with no package dependency.
- **Customers need the Swift 6.4.2 toolchain.** The installer only checks for it. `adiga run` and `adiga watch` call
  `swift build`.
- **Interface, not implementation.** The bundle exposes the module interfaces and `adiga_skia.h`, so the public API is
  visible. The implementation is compiled code.
- **Platform state of the bundle.** Windows is built and tested (the framework builds and links, and a generated app builds
  and starts). The macOS bundle path (`lib{name}.a`, `libtool`, CSkiaBinary architecture folders) is written but not yet
  run.
- **Packaging rules** (`scripts/repo.py`). Module archives come from `<Module>.lib` when SwiftPM wrote one, otherwise from
  the object files in `<Module>.objlib`. `icudtl.dat` is part of the runtime files. `_FoundationCShims` is not shipped
  because the Windows SDK provides that module. Do not add it, or every build fails with "redefinition of module".
- **Windows Skia.** SkParagraph needs the export patch in `ThirdParty/skia/patches/skparagraph-windows-export.patch`
  (applied to the local Skia checkout, not this repo). Without it `skparagraph.dll` has no import library. The shim defines
  `NOMINMAX` before any Windows header, because `min` and `max` are Windows macros.
- **Installed copies go stale.** A release does not update `~/.adiga` or `C:\.adiga`. Reinstall from a new bundle, and
  regenerate projects if their manifests changed.
