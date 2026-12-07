# Linux dependencies

This lists what Linux needs to build the framework and run its apps: the packages a developer installs, the libraries
an app needs on a user's machine, and what ships in the repository. Checked on Ubuntu 24.04 (Swift 6.4.3,
libdecor 0.2.2, libwayland 1.22.0, libxkbcommon 1.6.0, fontconfig 2.15, FreeType 2.13.2).

## Build machine

Install the Swift 6.4 toolchain (the repo pins the 6.4.x family), then the system development packages:

```bash
sudo apt install pkg-config libwayland-dev libxkbcommon-dev libdecor-0-dev libfontconfig-dev libfreetype-dev
```

| Package | Used for |
| --- | --- |
| `pkg-config` | Finds `wayland-client`, `wayland-cursor`, `xkbcommon`, `libdecor-0`, `fontconfig` and `freetype2` from `Package.swift` |
| `libwayland-dev` | Wayland client headers and `.pc` files (`CWaylandClient`, `CWaylandCursor`) |
| `libxkbcommon-dev` | Keyboard mapping headers (`CXkbcommon`) |
| `libdecor-0-dev` | Window titlebars and buttons (`CLibdecor`) |
| `libfontconfig-dev`, `libfreetype-dev` | Font lookup and rasterizing, used by the Skia shim on Linux |

Skia itself is not built on the developer machine. The built Linux Skia is committed under `ThirdParty/skia/Linux/`
(see `ThirdParty/skia/README.md`). Building the framework needs no further Skia tools.

## Runtime on a user's machine

An app built on Linux needs these shared libraries at run time. They are standard Ubuntu packages, so the installer
should depend on them rather than bundle them.

| Package | Why |
| --- | --- |
| `libwayland-client0` | Wayland connection |
| `libwayland-cursor0` | Cursor theme images, used when the compositor lacks `wp_cursor_shape_v1` (GNOME) |
| `libxkbcommon0` | Keyboard mapping |
| `libdecor-0-0` | Window decorations |
| `libdecor-0-plugin-1-gtk` | The GTK decoration plugin that libdecor loads on GNOME. Without it there is no titlebar |
| `libfontconfig1`, `libfreetype6` | Font lookup and rasterizing for text |

The Skia libraries bring in further system packages that most desktop installs already have: `libharfbuzz0b`,
`libharfbuzz-subset0`, `libpng16-16t64`, `libjpeg-turbo8`, `libwebp7`, `libicu74` and `libgl1`. A minimal machine or CI
runner may lack `libharfbuzz-subset0` (Skia loads `libharfbuzz-subset.so.0`) and `libgl1`; install them with
`sudo apt install libharfbuzz-subset0 libgl1`. Check the list with `ldd` on the built binary.

The Swift runtime (`libswiftCore`, `libFoundation`, `libdispatch`, and the rest in the toolchain's `usr/lib/swift/linux`)
must also be present. Either ship those libraries with the app, or link the Swift standard library statically.

## Shipped in the repository

The six Skia libraries are committed in `ThirdParty/skia/Linux/lib/` (about 12 MB): `libskia.so`, `libskparagraph.so`,
`libskshaper.so`, `libskunicode_core.so`, `libskunicode_icu.so` and `libbentleyottmann.so`.

**Packaging:** `scripts/linux/bundle-app.sh <executable> <folder>` copies an executable and every library it needs
that is not a system library into one folder: the Skia libraries, the Swift runtime, and the Foundation libraries. The
executable's RUNPATH starts with `$ORIGIN`, so the copies next to it are found first. The build-tree path in the RUNPATH
is only a development fallback. The system packages in the runtime table above are not copied. The target machine must
have them.

## Checking a build

```bash
ldd .build/debug/Counter | grep "not found"
```

Any line printed names a library the machine lacks. Run it on a clean machine, or after moving the Skia libraries, to
confirm the runtime list above.
