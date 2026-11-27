#!/bin/sh
# Downloads, verifies and packages the prebuilt Skia used by the CSkiaBinary artifact bundle.
# Source: JetBrains/skia-pack release m144-e2e6623374-4 (Skia m144, Release). Apple platforms only for now.
# Checksums are checked against ThirdParty/skia/SHA256SUMS before anything is extracted.
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SKIA="$ROOT/ThirdParty/skia"
TAG=m144-e2e6623374-4
BASE="https://github.com/JetBrains/skia-pack/releases/download/$TAG"
BUNDLE="$SKIA/CSkiaBinary.artifactbundle/CSkiaBinary"

cd "$SKIA"
for arch in arm64 x64; do
    zip="Skia-$TAG-macos-Release-$arch.zip"
    if [ ! -f "$zip" ]; then
        curl -L --fail --silent --show-error -o "$zip" "$BASE/$zip"
    fi
    shasum -a 256 -c SHA256SUMS --ignore-missing 2>/dev/null | grep "$zip: OK" >/dev/null || {
        echo "checksum mismatch for $zip" >&2; exit 1; }
    rm -rf "m144/macos-$arch"
    mkdir -p "m144/macos-$arch"
    unzip -q "$zip" -d "m144/macos-$arch"
    /usr/bin/libtool -static -o "m144/macos-$arch/libSkiaAll.a" "m144/macos-$arch/out/Release-macos-$arch"/*.a 2>/dev/null
done

rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/macos-arm64" "$BUNDLE/macos-x64"
cp -R "m144/macos-arm64/include" "$BUNDLE/include"
cp "m144/macos-arm64/libSkiaAll.a" "$BUNDLE/macos-arm64/libSkiaAll.a"
cp "m144/macos-x64/libSkiaAll.a" "$BUNDLE/macos-x64/libSkiaAll.a"
# skcms headers are included by SkGradientShader.h as "modules/skcms/skcms.h"; expose them from the bundle root.
mkdir -p "$BUNDLE/modules/skcms"
cp "m144/macos-arm64/modules/skcms/"*.h "$BUNDLE/modules/skcms/"
mkdir -p "$BUNDLE/modules/skcms/src"
cp "m144/macos-arm64/modules/skcms/src/"*.h "$BUNDLE/modules/skcms/src/"
# Text layout (E12-S2): SkParagraph, SkShaper and SkUnicode are compiled into libSkiaAll.a. Their headers include
# "modules/<name>/include/..." paths, so expose each module's include directory from the bundle root.
for module in skparagraph skshaper skunicode; do
  mkdir -p "$BUNDLE/modules/$module"
  cp -R "m144/macos-arm64/modules/$module/include" "$BUNDLE/modules/$module/include"
done
# The paragraph headers also include private Skia headers from src/ (for example src/core/SkLRUCache.h).
cp -R "m144/macos-arm64/src" "$BUNDLE/src"
echo "Skia m144 ready: $BUNDLE"
