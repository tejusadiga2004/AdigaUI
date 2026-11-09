# Contributing to Adiga

Adiga is a Swift-native, Flutter-style UI framework. Read `Adiga-Design.md` for the architecture and
`Adiga-Implementation-Plan.md` for the task list. Task IDs (`E<epic>-S<story>-T<task>`) go in commit messages.

## Setup

```sh
git config core.hooksPath scripts/hooks   # enables the swift-format pre-commit check
swift build
swift test
```

## Dependencies

- Open-source Swift packages, pinned by revision in `Package.swift` to the swift-6.4.2-RELEASE commits:
  `swift-foundation` (FoundationEssentials: Date, Data, URL, FileManager, ProcessInfo) and `swift-testing`.
- Minimum platform is macOS 15. Apple platforms use the SDK's `Foundation`; `FoundationEssentials` from swift-foundation is linked only on Linux and Windows (its own minimum is macOS 26). Raising the minimum requires the same change to `Package.swift` platforms.
- Bump both together, and only with the toolchain. Re-run the full test suite after a bump.
- Core modules import `FoundationEssentials`, not `Foundation`, so they stay free of AppKit and other platform frameworks.

## Layering rules

- Dependencies point downward only (Design §2). `AdigaFoundation` imports nothing from the framework.
- Core modules do not import Apple-only frameworks (UIKit, AppKit, CoreGraphics, Combine, SwiftUI).
  Platform math comes from the C library (`Darwin`, `Glibc`, `CRT`) behind `#if canImport`.
- Backends implement `RenderBackend`. Core code never names a backend.

## Coding conventions

- Swift 6 language mode, strict concurrency. No `@unchecked Sendable` without a comment explaining the lock.
- Shared mutable state uses `Synchronization.Mutex`. Global mutable variables are not allowed.
- UI-facing types are `@MainActor` (`ChangeNotifier`, `PlatformHost`). Background work posts to the `RunLoop`.
- Value types for descriptions (geometry, paint, commands). Reference types only for owners and caches.
- Doc comments on every public declaration. State the M0 limits explicitly ("Not yet: …").
- Names: lowerCamelCase members; types match Flutter names where the behavior matches.

## Tests and goldens

- Tests use [swift-testing](https://github.com/swiftlang/swift-testing) (`import Testing`, `@Test`, `#expect`, `#require`).
  Do not add XCTest cases.
- Every task ships with unit tests. Pixel behavior is checked by `SoftwareBackendTests`.
- Golden images live in `Tests/AdigaTestingTests/Goldens/` as `<name>.rgba` + `<name>.png`.
- Regenerate goldens only for an intentional rendering change:
  `ADIGA_UPDATE_GOLDENS=1 swift test`, then review the PNGs before committing.
- Failing golden checks write the actual image and a diff under `Goldens/_failures/` (not committed).
- CI never regenerates goldens (`ADIGA_UPDATE_GOLDENS=0`) and uploads `_failures/` as an artifact.

## Pull requests

- One task (or a small group of related tasks) per PR. Link the task IDs.
- CI must be green on macOS, Windows and Linux.
- Legal-sensitive files (LICENSE, NOTICE, third-party inventory) need review from Legal, Compliance or the
  relevant Omnissa control owner before merge.
