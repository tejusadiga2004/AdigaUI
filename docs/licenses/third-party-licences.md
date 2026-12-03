# Third-party licence inventory (E21-S3-T4)

Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.

Status: **not reviewed**. This inventory is the input to the review. It is not a licence approval.

## Swift packages (from `Package.resolved`)

Licence for each package was read from the LICENSE file in its checkout.

| Package | Version or revision | Licence | Used by | Notes |
|---|---|---|---|---|
| swift-foundation | `e4049b2d` | Apache-2.0 | `AdigaFoundation` (FoundationEssentials) | Shipped with apps |
| swift-foundation-icu | `f986d072` | Apache-2.0 | Transitive, via swift-foundation | Confirm it is shipped |
| swift-collections | 1.1.6 | Apache-2.0 | Transitive | Confirm where it is used and whether it is shipped |
| swift-testing | `288a2328` | Apache-2.0 | Test targets only | Not shipped |
| swift-syntax | `050f1a34` | Apache-2.0 | Build-time (macros) | Not shipped |
| swift-docc-plugin | 1.5.0 | Apache-2.0 | Build-time only (`generate-documentation`) | Not shipped |
| swift-docc-symbolkit | 1.0.0 | Apache-2.0 | Build-time, via swift-docc-plugin | Not shipped |

## Skia (`ThirdParty/`)

| Component | Version | Licence | Used by | Notes |
|---|---|---|---|---|
| Skia, macOS and Windows archives (JetBrains skia-pack) | m144, release `m144-e2e6623374-4` | BSD-3-Clause (Skia) | `CSkia`, `AdigaSkia` | Shipped with apps. The skia-pack repository is archived. The Linux zips from the same release are not used. |
| Skia, Linux local build (`ThirdParty/skia/Linux/`) | Milestone 161, source at `~/Workspace/skia` | BSD-3-Clause (Skia), presumed | `CSkia`, `AdigaSkia` (Linux) | Built locally, not from skia-pack. Bundled components not reviewed. Needs system ICU, GL, fontconfig (not bundled). |
| ICU, HarfBuzz and other components bundled in the skia-pack archives | Per archive | **Unknown: not reviewed** | Bundled in the Skia archives | Must be listed and checked |
| Skia, Windows local build (`windows-shared/`) | Milestone 160, HEAD `4802f18c7c` | BSD-3-Clause (Skia), presumed | `AdigaWin32` | Bundled components not reviewed. Version differs from the macOS archives (m144). |

## Open items for the reviewer

1. Confirm the licence of each bundled Skia component (ICU, HarfBuzz and the rest) in both the skia-pack archives and the Windows build.
2. Resolve the version mismatch: the macOS archives are m144, the Windows build is milestone 160 and the Linux build is milestone 161. Decide which versions ship.
3. Confirm whether swift-foundation-icu and swift-collections are shipped in the app or only linked at build time.
4. Confirm the attribution and notice text each Apache-2.0 and BSD-3-Clause component requires in the shipped app.
5. Plan the replacement of the archived skia-pack with a self-built, pinned Skia (noted in `ThirdParty/skia/README.md`).

## Sign-off

| Role | Name | Date | Decision |
|---|---|---|---|
| Legal | Data unavailable | Data unavailable | Not reviewed |
| Compliance | Data unavailable | Data unavailable | Not reviewed |
