#!/bin/sh
# Copies a Linux executable and the libraries it needs into one folder, so the app runs without the build tree (E19-S2-T3).
# System libraries (under /lib, /lib64 or /usr/lib) are left to the target machine; everything else is copied, including
# the Skia libraries from ThirdParty/skia/Linux/lib and the Swift runtime from the toolchain.
#
# Usage: scripts/linux/bundle-app.sh <executable> <output folder>
#
# The executable's RUNPATH starts with $ORIGIN, so the copies next to it are found first. The build-tree path that is
# also in the RUNPATH is only a fallback for development.
set -eu
if [ $# -ne 2 ]; then
    echo "usage: $0 <executable> <output folder>" >&2
    exit 2
fi
EXE=$1
OUT=$2
if [ ! -x "$EXE" ]; then
    echo "not an executable: $EXE" >&2
    exit 1
fi

mkdir -p "$OUT"
cp -f "$EXE" "$OUT/"

# ldd lists every library the executable loads, including the libraries those libraries need.
ldd "$EXE" | awk '/=>/ { print $3 }' | while read -r lib; do
    case "$lib" in
        ""|/lib/*|/lib64/*|/usr/lib/*) ;;
        *) cp -fL "$lib" "$OUT/" ;;
    esac
done

# Report what was copied and anything that did not resolve.
echo "bundled into $OUT:"
ls "$OUT"
if ldd "$OUT/$(basename "$EXE")" | grep -q "not found"; then
    echo "missing libraries:" >&2
    ldd "$OUT/$(basename "$EXE")" | grep "not found" >&2
    exit 1
fi
