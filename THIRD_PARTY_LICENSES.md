# Third-party license inventory

**Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.**

Status: planned dependencies from `Adiga-Design.md` §3 and `Adiga-Implementation-Plan.md` E0-S1-T3.
None of these is linked into the M0 build yet. License identifiers below are unverified and must be
checked against each project's own license file at the pinned version.

| Component | Used by | Planned milestone | License (to verify) | Notes |
|---|---|---|---|---|
| Skia | `AdigaSkia` (renderer) | M1 (E10) | BSD-3-Clause (to verify) | Build spike E0-S3 not started. Record exact version and any optional codecs. |
| HarfBuzz | `AdigaText` (shaping) | M2 (E12) | MIT (to verify) | |
| ICU | `AdigaText` (bidi, line breaking) | M2 (E12) | Unicode License V3 (to verify) | Confirm data-file redistribution terms. |

Swift toolchain and the Swift standard library are provided by the toolchain vendor and are not listed here.

The project `LICENSE` file has not been chosen. Do not add one without the approval above.
