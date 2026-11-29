# Prebuilt Skia (ThirdParty)

- **Source:** [JetBrains/skia-pack](https://github.com/JetBrains/skia-pack/releases/tag/m144-e2e6623374-4), release `m144-e2e6623374-4`, Skia m144, Release builds.
- **Status:** the repository is archived (read-only since 25 March 2026). Use it for E0-S3 and E10; plan to replace it with a self-built pinned Skia before a release.
- **License:** Skia is BSD-3-Clause. The skia-pack repository license and the bundled ICU and HarfBuzz licenses are **not yet reviewed**. Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
- **Integrity:** `SHA256SUMS` lists the SHA-256 of each downloaded zip. `scripts/skia/fetch-skia.sh` refuses to extract a zip that does not match.
- **Not committed:** the zips, the extracted `m144/` tree and the generated `CSkiaBinary.artifactbundle/CSkiaBinary/` directory. Regenerate them with `scripts/skia/fetch-skia.sh`.
- **Platforms:** `fetch-skia.sh` packages macOS arm64 and x64. Windows uses the committed `windows-shared/` (below).
  The Linux and Windows zips are downloaded but not packaged.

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
