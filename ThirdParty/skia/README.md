# Prebuilt Skia (ThirdParty)

- **Source:** [JetBrains/skia-pack](https://github.com/JetBrains/skia-pack/releases/tag/m144-e2e6623374-4), release `m144-e2e6623374-4`, Skia m144, Release builds.
- **Status:** the repository is archived (read-only since 25 March 2026). Use it for E0-S3 and E10; plan to replace it with a self-built pinned Skia before a release.
- **License:** Skia is BSD-3-Clause. The skia-pack repository license and the bundled ICU and HarfBuzz licenses are **not yet reviewed**. Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
- **Integrity:** `SHA256SUMS` lists the SHA-256 of each downloaded zip. `scripts/skia/fetch-skia.sh` refuses to extract a zip that does not match.
- **Not committed:** the zips, the extracted `m144/` tree and the generated `CSkiaBinary.artifactbundle/CSkiaBinary/` directory. Regenerate them with `scripts/skia/fetch-skia.sh`.
- **Platforms:** macOS arm64 and x64 only. Windows and Linux archives are downloaded but not packaged yet.
