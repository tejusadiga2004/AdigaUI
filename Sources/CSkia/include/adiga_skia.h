#ifndef ADIGA_SKIA_H
#define ADIGA_SKIA_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Draws a red rectangle (x, y, w, h) on a white N32 premultiplied raster surface of size width x height,
/// then returns the green channel of pixel (px, py). Returns -1 if the surface cannot be created or read.
/// Used to prove the prebuilt Skia static library links and renders.
int adiga_skia_probe_green(int width, int height, float x, float y, float w, float h, int px, int py);

/*
 * Canvas API (M1). Plain C only: Swift never sees Skia types (ADR 0001).
 *
 * All functions return 0 on success and -1 on failure, unless noted. On platforms other than Apple
 * the functions are stubs: canvas_create returns NULL and everything else returns -1.
 *
 * Pixels are RGBA8, straight (non-premultiplied) alpha, row-major, origin at the top-left, 4 bytes per pixel.
 * canvas_create copies the caller's pixels in; canvas_flush copies the result back into the same buffer.
 * The buffer must stay valid until canvas_flush returns.
 *
 * State (matrix and clip) is kept by Skia's save/restore stack. Restore with an empty stack is a no-op.
 */

typedef struct adiga_skia_canvas adiga_skia_canvas;

/// Enum values for adiga_skia_paint fields.
enum {
    ADIGA_SKIA_STYLE_FILL = 0,
    ADIGA_SKIA_STYLE_STROKE = 1,

    ADIGA_SKIA_CAP_BUTT = 0,
    ADIGA_SKIA_CAP_ROUND = 1,
    ADIGA_SKIA_CAP_SQUARE = 2,

    ADIGA_SKIA_JOIN_MITER = 0,
    ADIGA_SKIA_JOIN_ROUND = 1,
    ADIGA_SKIA_JOIN_BEVEL = 2,

    ADIGA_SKIA_SHADER_NONE = 0,
    ADIGA_SKIA_SHADER_LINEAR = 1,

    ADIGA_SKIA_TILE_CLAMP = 0,
    ADIGA_SKIA_TILE_REPEAT = 1,
    ADIGA_SKIA_TILE_MIRROR = 2
};

/// Paint for draw calls. Colors are straight RGBA8.
/// When `shader` is ADIGA_SKIA_SHADER_LINEAR, the gradient runs from (from_x, from_y) to (to_x, to_y) in local
/// space (the current matrix applies), with `gradient_count` stops. `gradient_colors` holds
/// gradient_count * 4 bytes (RGBA) and `gradient_stops` holds gradient_count positions in [0, 1].
/// `gradient_colors_length` (bytes) and `gradient_stops_length` (floats) give the actual array sizes; the shim
/// rejects a paint whose arrays are shorter than gradient_count requires. Both arrays are read during the call only.
typedef struct adiga_skia_paint {
    uint8_t red;
    uint8_t green;
    uint8_t blue;
    uint8_t alpha;
    int32_t style;              /* ADIGA_SKIA_STYLE_* */
    float stroke_width;         /* local space */
    int32_t cap;                /* ADIGA_SKIA_CAP_* */
    int32_t join;               /* ADIGA_SKIA_JOIN_* */
    int32_t anti_alias;         /* 0 or 1 */
    int32_t shader;             /* ADIGA_SKIA_SHADER_* */
    float from_x;
    float from_y;
    float to_x;
    float to_y;
    int32_t tile_mode;          /* ADIGA_SKIA_TILE_* */
    int32_t gradient_count;
    const uint8_t* gradient_colors;
    const float* gradient_stops;
    int32_t gradient_colors_length;   /* bytes available at gradient_colors */
    int32_t gradient_stops_length;    /* floats available at gradient_stops */
} adiga_skia_paint;

/// Creates a canvas over an RGBA8 straight-alpha buffer of width x height pixels. Returns NULL on failure.
adiga_skia_canvas* adiga_skia_canvas_create(uint8_t* rgba, int width, int height);

/// Writes the canvas pixels back into the buffer given to canvas_create.
int adiga_skia_canvas_flush(adiga_skia_canvas* canvas);

/// Releases the canvas. Does not flush. NULL is allowed.
void adiga_skia_canvas_destroy(adiga_skia_canvas* canvas);

/// Pushes the state. Restores the matrix and clip on the matching restore.
int adiga_skia_save(adiga_skia_canvas* canvas);

/// Pushes the state and starts an offscreen layer composited with `opacity` (0..1) at restore.
int adiga_skia_save_layer(adiga_skia_canvas* canvas, float opacity);

/// Pops the state; for a layer, composites the layer.
int adiga_skia_restore(adiga_skia_canvas* canvas);

int adiga_skia_translate(adiga_skia_canvas* canvas, float dx, float dy);

/// Post-concatenates a 2D affine matrix in SkMatrix order:
/// x' = scale_x * x + skew_x * y + trans_x ; y' = skew_y * x + scale_y * y + trans_y.
int adiga_skia_concat_affine(adiga_skia_canvas* canvas,
                             float scale_x, float skew_x, float trans_x,
                             float skew_y, float scale_y, float trans_y);

/// Intersects the clip with a hard-edged rectangle (left, top, right, bottom) in local space.
int adiga_skia_clip_rect(adiga_skia_canvas* canvas, float left, float top, float right, float bottom);

/// Intersects the clip with a hard-edged rounded rectangle. `radii` holds 8 floats: the x and y radius
/// of top-left, top-right, bottom-right, bottom-left, in that order.
int adiga_skia_clip_rrect(adiga_skia_canvas* canvas, float left, float top, float right, float bottom,
                          const float* radii);

/// Intersects the clip with a hard-edged path given as polylines. Each contour is closed implicitly.
/// `points` holds `point_count` x,y pairs for all contours in order; `counts[i]` is the point count of contour i.
/// The shim rejects the call (returns -1) when a count is negative or the counts add up to more than `point_count`.
/// `even_odd` is 0 for nonzero winding and 1 for even-odd.
int adiga_skia_clip_polygons(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                             int32_t contour_count, int32_t point_count, int32_t even_odd);

/// Fills the whole canvas (clipped) with a straight RGBA8 color, source-over.
int adiga_skia_draw_color(adiga_skia_canvas* canvas, uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha);

/// Fills or strokes a rectangle (left, top, right, bottom) in local space.
int adiga_skia_draw_rect(adiga_skia_canvas* canvas, float left, float top, float right, float bottom,
                         const adiga_skia_paint* paint);

/// Fills or strokes a rounded rectangle. `radii` has the same layout as adiga_skia_clip_rrect.
int adiga_skia_draw_rrect(adiga_skia_canvas* canvas, float left, float top, float right, float bottom,
                          const float* radii, const adiga_skia_paint* paint);

/// Fills or strokes a path given as polylines (same layout and validation as adiga_skia_clip_polygons).
/// `closed[i]` is 1 when contour i is closed, 0 when open (open contours are only meaningful for strokes).
int adiga_skia_draw_polygons(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                             const int32_t* closed, int32_t contour_count, int32_t point_count,
                             int32_t even_odd, const adiga_skia_paint* paint);

#ifdef __cplusplus
}
#endif

#endif /* ADIGA_SKIA_H */
