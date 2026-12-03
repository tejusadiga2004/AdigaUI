# Prebuilt Skia (ThirdParty)

- **Source:** [JetBrains/skia-pack](https://github.com/JetBrains/skia-pack/releases/tag/m144-e2e6623374-4), release `m144-e2e6623374-4`, Skia m144, Release builds.
- **Status:** the repository is archived (read-only since 25 March 2026). Use it for E0-S3 and E10; plan to replace it with a self-built pinned Skia before a release.
- **License:** Skia is BSD-3-Clause. The skia-pack repository license and the bundled ICU and HarfBuzz licenses are **not yet reviewed**. Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
- **Integrity:** `SHA256SUMS` lists the SHA-256 of each downloaded zip. `scripts/skia/fetch-skia.sh` refuses to extract a zip that does not match.
- **Not committed:** the zips, the extracted `m144/` tree and the generated `CSkiaBinary.artifactbundle/CSkiaBinary/` directory. Regenerate them with `scripts/skia/fetch-skia.sh`.
- **Platforms:** `fetch-skia.sh` packages macOS arm64 and x64. Windows uses the committed `windows-shared/` (below).
  Linux uses the committed `Linux/` build (milestone 161, below). The Linux and Windows m144 zips are downloaded but not packaged.

## Windows: `windows-shared/`

`windows-shared/` is a local Skia build, committed so Windows builds and CI can link without fetching. It is not produced
by `fetch-skia.sh`.

- **Source:** Skia milestone 160, built from `D:\Workspace\skia` (HEAD `4802f18c7c` at build time).
- **Build:** the system-library flags must stay in the arguments, or Skia looks for system libpng and fails:

  ```powershell
  cd D:\Workspace\skia
  gn gen out\Shared --args="is_official_build=true is_component_build=true skia_use_system_libpng=false skia_use_system_zlib=false skia_use_system_expat=false skia_use_system_icu=false skia_use_system_harfbuzz=false skia_use_system_libjpeg_turbo=false skia_use_system_libwebp=false skia_use_direct3d=true"
  ninja -C out\Shared skia skshaper skunicode_core skunicode_icu skparagraph
  ```

  `gn gen` overwrites `out/Shared/args.gn`. Keep a copy first if you need the old settings.
- **Copied from `out/Shared`:** `lib/` gets the import libraries, renamed (`skia.dll.lib` becomes `lib/skia.lib`, and the same
  for `skshaper`, `skunicode_core` and `skunicode_icu`). `bin/` gets `skia.dll`, `skparagraph.dll`, `skshaper.dll`,
  `skunicode_core.dll`, `skunicode_icu.dll` and `icudtl.dat`. `include/` holds the headers, including `gpu/ganesh/d3d` and
  `modules/skcms`.
- **SkParagraph (text):** the paragraph classes are exported from `skparagraph.dll` by `patches/skparagraph-windows-export.patch`,
  which adds an `SKPARAGRAPH_API` export macro (`modules/skparagraph/include/SkParagraphAPI.h`) to the public classes and
  defines `SKPARAGRAPH_IMPLEMENTATION` for the target in `modules/skparagraph/BUILD.gn`. Apply it to the Skia checkout
  before the build (`git apply`). Without it the DLL has no import library and text cannot link.
- **Also copied for SkParagraph:** `lib/skparagraph.lib` (from `out/Shared/skparagraph.dll.lib`), the headers of
  `modules/skparagraph/include` and `modules/skunicode/include`, and the private `src/` headers those include (`src/core/SkUTF.h`
  and the rest, copied as `.h` files only).
- **At run time:** `bin/` must be on `PATH`. CI adds it with `GITHUB_PATH`. `icudtl.dat` must sit beside the Skia DLLs; the
  release bundle's `runtime/` folder has it.
- **Limits:** Vulkan is not compiled in. The bundled ICU and the other components have not been licence-reviewed, the same
  as the macOS archives.

## Linux: `Linux/` (milestone 161)

`Linux/` is a local Skia build, committed so Linux builds can link without fetching. It is not produced by `fetch-skia.sh`.
The system packages for Linux builds and runtime, and the Skia `$ORIGIN` packaging gap, are in `docs/linux-dependencies.md`.
Linux uses milestone 161 (not m144, the version used on macOS, or m160, used on Windows). The reason and the open checks
are in `Adiga-Linux-Plan.md` (resolved decision 5).

- **Source:** Skia milestone 161, source checkout at `~/Workspace/skia` (`SK_MILESTONE 161`). Built from the `out/Shared`
  directory.
- **Build flags** (`Linux/args.gn`): `is_official_build=true`, `is_component_build=true`, `is_debug=false`,
  `skia_use_vulkan=true`, `skia_use_gl=true`, `skia_enable_skparagraph=true`. Without the last flag `libskparagraph.so`
  is a stub with no exports and text cannot link.
- **Build command** (run in `~/Workspace/skia`, after `gn gen out/Shared --args=...` with the flags above):

  ```bash
  third_party/ninja/ninja -C out/Shared libskia.so libskshaper.so libskunicode_core.so libskunicode_icu.so libskparagraph.so
  ```

- **Contents:**
  - `lib/`: shared libraries `libskia.so`, `libskparagraph.so`, `libskshaper.so`, `libskunicode_core.so`,
    `libskunicode_icu.so`, `libbentleyottmann.so`.
  - `include/`: the headers of the same build (391 files), including `gpu/ganesh/vk`, the GL backend headers, and
    `include/private/SkAPI.h` (the `SK_API` export macro that the paragraph headers use).
  - `modules/`: the headers the shim and SkParagraph need: `skcms` (headers and `src/`), `skparagraph/include` and
    `skunicode/include`.
  - `src/core/SkUTF.h`: a private header that `modules/skunicode/include/SkUnicode.h` includes. Copied as a `.h` file
    only, as for Windows.
- **SkParagraph exports (SK_API patch):** the paragraph classes had no export macro in the checkout, so `libskparagraph.so`
  exported no symbols. The `modules/skparagraph/include` headers in `Linux/` are patched: `SK_API` is added to 21
  class and struct definitions across 12 headers, and each file includes `include/private/SkAPI.h`. The patched copies
  are committed here. The checkout at `~/Workspace/skia` carries the same change, so a rebuild keeps it. The library
  exports 94 `textlayout` symbols after the patch.
- **Shim flags:** the shim builds with `-std=c++20` on Linux (Skia 161 needs C++20). `Package.swift` sets the header path
  to `ThirdParty/skia/Linux` and links `skia`, `skshaper`, `skunicode_core`, `skunicode_icu`, `skparagraph` and
  `fontconfig`. The library directory is also an rpath, so binaries find the `.so` files without `LD_LIBRARY_PATH`.
- **Text font manager:** on Linux the shim uses `SkFontMgr_New_FontConfig` with a FreeType scanner (the text section of
  `Sources/CSkia/adiga_skia.cpp`).
- **Backends:** Vulkan and GL are compiled in. The m144 Linux zip has GL only.
- **Run-time dependencies:** `libskunicode_icu.so` needs the system `libicuuc.so.74`. `libskia.so` needs the system GL,
  fontconfig, FreeType, HarfBuzz, libpng, libjpeg, libwebp and libexpat. None of these are bundled. The build directory
  has no `icudtl.dat`.
- **Checked:** `Sources/CSkia/adiga_skia.cpp` and `adiga_skia_codec.cpp` compile with g++ (C++20, `ADIGA_SKIA_ENABLED`)
  against the 161 headers and link against `lib/libskia.so`. A smoke test drew a rectangle through the raster canvas and
  read it back correctly. The committed `Linux/` root (`include/`, `modules/`, `lib/`) is self-contained for the raster
  path: the shim compiles against it alone, and the smoke test runs against `lib/libskia.so` (byte-identical to the
  source build).
- **Text (SkParagraph) on Linux:** the 7 `SkiaTextTests` pass, covering measurement, wrapping, caret positions, glyph
  drawing into the framebuffer and the line-limit ellipsis. The full `swift test` run passes on Linux.
- **Not yet checked:** the GPU (Vulkan or GL) paths are not built on Linux by the shim. The 161 release notes are not in
  the source checkout, so API changes from 160 to 161 are unknown beyond the shim's raster and text calls.
- **Behaviour change:** Linux drawing now goes through the Skia raster canvas. Before, `SkiaBackend.render` was a no-op
  on Linux. Check the drawn output in a real Wayland session, not only in tests.
- **Licence:** the bundled components are not reviewed (see `docs/licenses/third-party-licences.md`).
