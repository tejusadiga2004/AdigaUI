# 0001: Call Skia through a C shim, not Swift C++ interop

- **Status:** Accepted for M0 (E0-S3-T5). Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner before the Skia binaries ship.
- **Tasks:** E0-S3-T4 (binary target), E0-S3-T5 (this decision).
- **Date:** 2026-11-10

## Context

Adiga renders through Skia (Design §8). Skia is a C++ library. Two ways to call it from Swift:

1. **Swift C++ interop**: import Skia's C++ headers directly from Swift.
2. **C shim**: a small C++ file that exposes a plain C API, which Swift imports as a C module.

The choice affects every backend call site, the build on each OS, and how far the binary target leaks Skia's C++ types into framework code.

## Options

| | Swift C++ interop | C shim (chosen) |
|---|---|---|
| Surface Swift sees | Skia's C++ types and templates (`sk_sp`, `SkRect`, …) | Plain C functions and structs |
| Toolchain coupling | Needs Swift's C++ interop mode and matching Skia headers; header parsing is fragile across Skia revisions | Only the shim is compiled by Swift's C++ compiler; Swift sees C |
| Binary target | Skia headers must be visible to every Swift target that uses them | Headers only needed by the shim target |
| Iteration cost | Each Skia API change is visible to framework code | Changes stay inside the shim |
| Platform risk | Interop has to work on macOS, Windows and Linux before any rendering works | Shim is a small C++ file; cheap to gate per platform |

## Evidence (M0 spike, macOS arm64)

- **Prebuilt static library:** JetBrains skia-pack m144 Release, merged into one `libSkiaAll.a` (82 MB arm64, 91 MB x64) with `libtool`.
- **Plain C++ probe:** `adiga_skia_probe_green` draws a red rectangle on an N32 premultiplied raster surface and reads a pixel back. Output: inside = 0 (red), outside = 255 (white).
- **Swift path:** the same function is called from Swift through a C module map. Swift returned 0, 255, and -1 for an out-of-range pixel.
- **Artifact bundle:** `CSkiaBinary.artifactbundle` (static library, headers under `CSkiaBinary/include`) builds the shim without any header paths outside the bundle.
- **Package build:** `swift build` and `swift test` succeed on macOS. The CI macOS and Linux jobs build; Windows is disabled (see Consequences).

## Decision

Call Skia through `Sources/CSkia`, a small C++ target that exposes a C API in `include/adiga_skia.h`. Only that target includes Skia headers. Swift code imports the C module and never sees Skia types.

## Consequences

- Every Skia call goes through a C function in the shim. Shim functions take and return plain C types (ints, floats, pointers to C structs).
- The shim is compiled with `cxxLanguageStandard: .cxx17` and gated to Apple platforms in `Package.swift` until the other platforms are merged.
- Windows is disabled in CI. Its failure is a `Testing` product link error against `FoundationEssentials` (see `Package.swift`, test targets). Re-enable it after that is fixed.
- Linux Skia is downloaded but not merged or linked. The shim's Linux path returns -1, so Linux runs without rendering through Skia.
- Prebuilt binaries are from an archived upstream (JetBrains skia-pack). Plan to replace them with a self-built, pinned Skia before a release. See `ThirdParty/skia/README.md`.

## Alternatives rejected

- **Swift C++ interop for all of Skia.** Rejected for M0: it couples framework code to Skia's C++ API and to the interop mode of each Swift toolchain. Revisit when a Skia API needs to be called from many places and the shim becomes the bottleneck.
- **A third-party Swift Skia wrapper (for example cskia).** Rejected: its license and Skia version are not confirmed, and it would replace our pinned binaries with an unreviewed package.
