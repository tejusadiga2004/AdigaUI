# Beta release checklist (E21-S3-T5)

Scope: a developer beta of the Adiga framework. macOS is the supported platform. Windows is partly built. Linux is not
started. Installers and packaging are not part of this beta (Adiga is a developer framework).

Work through each item. Record the result, the date and who checked it.

## 1. Build

- [ ] `swift build` succeeds at the repository root.
- [ ] `swift build` succeeds in `Packages/AdigaMaterial`, `Packages/AdigaCupertino` and `Packages/AdigaGallery`.
- [ ] `swift build --product adiga` succeeds.
- [ ] A generated app builds: `adiga create HelloApp --framework <checkout>`, then `swift build` in `HelloApp`.

## 2. Tests

- [ ] `swift test` passes at the repository root (framework, gestures, rendering, testing utilities, dev tools).
- [ ] `swift test` passes in `Packages/AdigaMaterial` (29 tests at the last run).
- [ ] `swift test` passes in `Packages/AdigaCupertino` (14 tests at the last run).
- [ ] `swift test -c release --filter PerformanceBenchmarkTests` passes. The budgets are enforced in release builds only:
      text list mount 70 ms or less; rebuild average 0.5 ms or less.
- [ ] Leak audit (`MemoryLeakAuditTests`) and stress tests (`StressTests`) pass.

## 3. On-screen checks (macOS)

- [ ] `TodoDemo` runs. Add, check and delete a todo.
- [ ] `Gallery` (`Packages/AdigaGallery`) runs. Every control responds, and tabs show their body.
- [ ] A generated app runs. The app bar, the centred counter and the corner button are placed correctly, and the
      button's edges are smooth.
- [ ] The Cupertino dialog and the Material dialog are centred, their height matches their content, and their scrim
      covers the window.
- [ ] A right-click context menu opens, and a tap outside it closes it.
- [ ] The multi-window demo opens and closes windows (`MultiWindowDemo`).

## 4. Documentation

- [ ] `swift package --allow-writing-to-directory docs/api generate-documentation --target Adiga --output-path docs/api --transform-for-static-hosting`
      succeeds, and the getting-started article loads.
- [ ] `docs/writing-an-app.md` matches the current limits.
- [ ] `docs/api` is not committed (it is in `.gitignore`).

## 5. Licences and legal

- [ ] The third-party inventory (`docs/licenses/third-party-licences.md`) is reviewed and signed off by Legal and
      Compliance. Draft only. Review required by Legal, Compliance, or relevant Omnissa control owner.
- [ ] Open items in the inventory are resolved: the Skia version (m144 for macOS, milestone 160 for Windows, milestone 161 for Linux), the
      bundled ICU and HarfBuzz licences, and the shipped status of swift-foundation-icu and swift-collections.
- [ ] Attribution and notice text for Apache-2.0 and BSD-3-Clause components is included.

## 6. Known blockers and limits

Blockers to fix or accept before the beta:
- [ ] `adiga create <name> --git <url>` produces an app that does not build, because the git checkout lacks the
      generated Skia headers (`modules/skcms`). Use `--framework <path>` until this is fixed, or fix it before the beta.
- [ ] Windows: the UI Automation accessibility bridge (E18) and the multi-window support (E22) are written but not
      checked on Windows.
- [ ] Linux: not built.
- [ ] The Metal path is not covered by `swift test` (it was checked on screen only).

Limits to state in the beta notes (from `docs/writing-an-app.md`, section 13):
- No animation API. State changes are immediate.
- No safe area. Layout uses the whole window.
- Scroll wheel scale on a Logitech mouse is not calibrated (an assumed 10 points per line).
- Hot reload restarts the app. It keeps `Codable` `@State`; other state is lost.
- Tooltip and dropdown push content down rather than floating over it.
- The slider supports drag but not tap.
- Switches, checkboxes, radios and sliders use the button role, because the framework has no toggled or slider role.

## 7. Sign-off

| Area | Checked by | Date | Result |
|---|---|---|---|
| Build | Data unavailable | Data unavailable | Pending |
| Tests and benchmarks | Data unavailable | Data unavailable | Pending |
| On-screen checks | Data unavailable | Data unavailable | Pending |
| Documentation | Data unavailable | Data unavailable | Pending |
| Licences and legal | Data unavailable | Data unavailable | Pending (Legal and Compliance) |
