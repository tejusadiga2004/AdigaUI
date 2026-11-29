# Building the API documentation

The `Adiga` module has a DocC catalog at `Sources/Adiga/Adiga.docc`. It holds the landing page and the
getting-started article (`Docs/writing-an-app.md` is the full guide).

## In Xcode

1. Open `Package.swift` in Xcode.
2. Select the `Adiga` scheme.
3. Choose **Product > Build Documentation**.

The documentation opens in the Xcode documentation viewer.

## From the command line

```bash
swift package --allow-writing-to-directory docs/api generate-documentation \
    --target Adiga --output-path docs/api --transform-for-static-hosting
```

The output is in `docs/api`. The `swift-docc-plugin` package is a build-time dependency only; it is not linked into
any product. Its licence is part of E21-S3-T4 (Legal review), which is draft-only until Legal or Compliance signs off.
