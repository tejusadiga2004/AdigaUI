# Adiga

A Swift-native, Flutter-style declarative UI framework for desktop. Adiga draws every pixel itself through its own
rendering pipeline (no native widgets), with a software reference backend and a Skia backend.

## Install from a release build

Download the bundle from the [Releases page](https://github.com/tejusadiga2004/AdigaUI/releases). Pick the zip for your platform:

- macOS (Apple silicon): `adiga-<version>-macos-arm64.zip`
- Windows (x64): `adiga-<version>-windows-x64.zip`

**Requirements:** a Swift 6.4.x toolchain. The installer checks for it but does not install it.

**macOS (Apple silicon)**

1. Download `adiga-<version>-macos-arm64.zip` from the release, or with the GitHub CLI:

   ```bash
   gh release download <tag> --repo tejusadiga2004/AdigaUI -p "adiga-*-macos-arm64.zip"
   ```

2. Unzip it and check the download (optional, only if `SHA256SUMS.txt` is attached to the release):

   ```bash
   unzip adiga-<version>-macos-arm64.zip
   shasum -a 256 -c SHA256SUMS.txt
   ```

3. Install from the unzipped bundle folder:

   ```bash
   cd adiga-<version>-macos-arm64
   chmod +x install.sh
   sh install.sh
   ```

   The script installs to `~/.adiga`, sets `ADIGA_HOME` and adds `bin` to your `PATH`. Open a new terminal afterwards.

**Windows (x64)**

1. Download `adiga-<version>-windows-x64.zip` from the release, then unzip it. Or in PowerShell:

   ```powershell
   gh release download <tag> --repo tejusadiga2004/AdigaUI -p "adiga-*-windows-x64.zip"
   Expand-Archive adiga-<version>-windows-x64.zip -DestinationPath .
   ```

2. Install from the unzipped bundle folder:

   ```powershell
   cd adiga-<version>-windows-x64
   powershell -ExecutionPolicy Bypass -File install.ps1
   ```

   The script installs to `%USERPROFILE%\.adiga`, sets `ADIGA_HOME` for your user and adds the `bin` and `runtime` folders to your `PATH`. Open a new terminal afterwards.

**Check the install**

```bash
adiga --version
```

## Create a new app

After installing the release, `adiga create` writes a new app project. It uses only the installed release, so it works
from any folder and needs no AdigaUI checkout.

1. Create the project in the current folder. The name must start with a letter and use only letters, digits and `_`:

   ```bash
   adiga create MyApp
   ```

2. Build and run it from the project folder:

   ```bash
   cd MyApp
   adiga run MyApp
   ```

   `adiga watch MyApp` does the same and rebuilds and restarts the app whenever a Swift file under `Sources/` changes, keeping `Codable` `@State` across the restart.
   `swift run MyApp` also works, because the project is a normal Swift package.

3. Edit `Sources/MyApp/main.swift` to change the app. The starter app has an app bar, a centred counter and a Material
   **Tap** button in the bottom right.

The project's `README.md` repeats these steps. The Windows installer already adds the `runtime` folder, which holds the
Skia DLLs, to your `PATH`, so no extra step is needed after installing.

If `adiga create` reports that no installed Adiga framework was found, install the release first, or set `ADIGA_HOME` to
the folder that contains `framework\adiga.json`.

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

- Swift 6.4.x (see `.github/workflows/ci.yml`).
- macOS 15 or later for the macOS build. Linux is built and tested by CI without Skia.
- Windows 11 with a Swift 6.4.x toolchain. The Skia DLLs in `ThirdParty/skia/windows-shared/bin` must be on `PATH` to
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

Repository tasks are in `scripts/repo.py`. It needs only Python 3.8 or later, on Windows, macOS and Linux (use `python3` on
macOS and Linux):

```sh
python scripts/repo.py build [--output <folder>] [--configuration debug|release]   # programs and Skia DLLs to build/ by default
python scripts/repo.py test [--filter <test>]                                       # unit tests
python scripts/repo.py fetch-dependencies                                # download the packages the build needs, only if not already here
python scripts/repo.py clean [--keep-swift-build] [--remove-dependencies] # build output and dist/; dependencies are kept unless --remove-dependencies
python scripts/repo.py release [--skip-build] [--skip-tests]                       # build, tests, then the dist/ zip with its checksum
python scripts/repo.py install-swift [--url <url>] [--sha256 <hash>] [--dry-run]   # install the Swift 6.4 toolchain (6.4.2 is the download)
```

`test` adds the Swift Testing and XCTest runtime folders and the Skia DLLs to `PATH` on Windows for the run. Without them,
the test runners fail to load their DLLs (exit code 0xC0000135), and `swift test` reports failures in several targets.

`install-swift` downloads the official Windows installer for Swift 6.4.2 and runs it. Any 6.4.x toolchain passes the checks. On macOS and Linux, pass `--url` with
the package or tarball for your machine from https://www.swift.org/install/, because the script does not know the exact
address for 6.4.2 on those systems. Use `--dry-run` to see the steps first.

The Counter flags are documented in `Examples/Counter/main.swift`: `--cpu`, `--cursor-demo`, `--pump-frames N`, `--seconds S`,
`--taps-per-second T`.

## Release

Run a release from a clean checkout of the commit you want to ship:

```sh
sh scripts/skia/fetch-skia.sh                # macOS only, once: generates the Skia artifact bundle
python3 scripts/repo.py release              # builds, runs the tests, then writes the bundle
```

`release` runs eight steps and stops at the first failure. Each step prints its name and timing:

1. Builds the release configuration (`swift build -c release`). Skipped by `--skip-build`.
2. Runs the unit tests. Skipped by `--skip-tests`.
3. Stages the command-line tool (`adiga`) and, on Windows, the Skia DLLs.
4. Packages the compiled framework: static libraries and Swift and C modules, with no source code. The layout is described by `framework/adiga.json`.
5. Copies the README, licences, the widget reference, the writing guide and the installer.
6. Writes `VERSION.txt` with the version, commit, build time and Swift version.
7. Zips the staged folder.
8. Writes the SHA-256 checksum.

The output is `dist/adiga-<version>-<os>-<arch>.zip`, with its checksum in `dist/SHA256SUMS.txt`. The version comes from `git describe`.

Check these before you distribute a bundle:

- **Commit everything first.** A release made with uncommitted changes has `-dirty` in its version and prints a warning. It is not a clean release.
- **Legal review.** The licence and third-party notices in the bundle are drafts. Legal, Compliance or the relevant control owner must review them before release (`VERSION.txt` says the same).
- **Linking the CSkia shim.** Step 4 expects the C++ shim's objects in `.objlib` folders. On the current macOS toolchain, SwiftPM links them into one `CSkia.o`, and the script uses that file when no `.objlib` folder exists.
- **Skia on macOS.** `fetch-skia.sh` must have run first, or the Skia targets do not build.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AI-KNOWLEDGE.md](AI-KNOWLEDGE.md) before changing code. Task IDs go in
commit messages.

## Licence and third-party notices

See [LICENSE](LICENSE), [NOTICE](NOTICE) and [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md). The Skia licence
review for the bundled archives is not complete.
Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
