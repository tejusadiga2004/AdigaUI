#ifndef ADIGA_SKIA_H
#define ADIGA_SKIA_H

#ifdef __cplusplus
extern "C" {
#endif

/// Draws a red rectangle (x, y, w, h) on a white N32 premultiplied raster surface of size width x height,
/// then returns the green channel of pixel (px, py). Returns -1 if the surface cannot be created or read.
/// Used to prove the prebuilt Skia static library links and renders.
int adiga_skia_probe_green(int width, int height, float x, float y, float w, float h, int px, int py);

#ifdef __cplusplus
}
#endif

#endif /* ADIGA_SKIA_H */
