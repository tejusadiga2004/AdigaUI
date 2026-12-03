# Wayland protocol XML (vendored)

Pinned copies of the protocol definitions used by the Linux embedder (E17). They are the input to `wayland-scanner`,
which generates the C glue that `CWayland` compiles. Pinned so that builds do not depend on the system package versions.

| Directory | Source | Files |
|---|---|---|
| `1.45/` | `wayland-protocols` tag `1.45` (gitlab.freedesktop.org/wayland/wayland-protocols) | xdg-shell (stable), viewporter (stable), fractional-scale-v1 (staging), cursor-shape-v1 (staging), text-input-unstable-v3 (unstable) |
| `../wayland/1.22.0/` | `wayland` tag `1.22.0` (matches the system libwayland 1.22.0): core `wayland.xml` | the core client protocol |

Licences: `COPYING` in each directory (MIT for wayland-protocols, MIT for wayland). Checksums are in `SHA256SUMS` in each directory.
Review with the other third-party components (`docs/licenses/third-party-licences.md`).
