#!/bin/sh
# Generates the C glue for the vendored Wayland protocols (E17-S0-T1).
# Run after changing a protocol XML or the wayland-scanner version. Needs wayland-scanner (libwayland-bin).
#
# Output: headers go to Sources/CWayland/include/ (public, so Swift can import them), .c files to Sources/CWayland/protocols/:
#   <name>-client-protocol.h  for every protocol (declarations), in include/
#   <name>-client-protocol.c  for extension protocols only, in protocols/. The core protocol's code is in libwayland-client,
#                             so the core gets a header only (otherwise its interface symbols would be defined twice).
set -eu
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT="$ROOT/Sources/CWayland/include"
SRC="$ROOT/Sources/CWayland/protocols"
PROTO="$ROOT/ThirdParty/wayland-protocols/1.45"
CORE="$ROOT/ThirdParty/wayland/1.22.0/wayland.xml"
SCANNER=$(command -v wayland-scanner) || { echo "wayland-scanner not found (install libwayland-bin)" >&2; exit 1; }

mkdir -p "$OUT" "$SRC"
rm -f "$OUT"/*-client-protocol.h "$SRC"/*-client-protocol.c

"$SCANNER" client-header "$CORE" "$OUT/wayland-client-protocol.h"

gen() {
    xml="$1"; name=$(basename "$xml" .xml)
    # Strip the version suffix used by unstable protocols, e.g. text-input-unstable-v3 -> text-input-v3.
    base=$(echo "$name" | sed 's/-unstable-/-/')
    "$SCANNER" client-header "$xml" "$OUT/$base-client-protocol.h"
    "$SCANNER" private-code "$xml" "$SRC/$base-client-protocol.c"
}
gen "$PROTO/stable/xdg-shell/xdg-shell.xml"
gen "$PROTO/stable/viewporter/viewporter.xml"
gen "$PROTO/staging/fractional-scale/fractional-scale-v1.xml"
gen "$PROTO/staging/cursor-shape/cursor-shape-v1.xml"
gen "$PROTO/unstable/text-input/text-input-unstable-v3.xml"
# cursor-shape-v1 refers to the tablet tool interface, so the tablet protocol is generated too.
gen "$PROTO/unstable/tablet/tablet-unstable-v2.xml"
echo "generated:"; ls "$OUT" "$SRC"
