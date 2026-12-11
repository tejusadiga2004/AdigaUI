#ifndef ADIGA_SKIA_H
#define ADIGA_SKIA_H

#include <stddef.h>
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
    /* Added for radial and sweep gradients (E10-S1-T7). Unused for other shaders. */
    float radius;                     /* ADIGA_SKIA_SHADER_RADIAL: radius around (from_x, from_y) */
    float start_angle;                /* ADIGA_SKIA_SHADER_SWEEP: radians, around (from_x, from_y) */
    float end_angle;                  /* ADIGA_SKIA_SHADER_SWEEP: radians */
    /* Added for native-view underlays. Zero (the default of a zeroed struct) is source-over. */
    int32_t blend_mode;               /* ADIGA_SKIA_BLEND_* */
} adiga_skia_paint;

enum {
    ADIGA_SKIA_BLEND_SRC_OVER = 0,
    ADIGA_SKIA_BLEND_CLEAR = 1
};

/// Shader values added for E10-S1-T7. Radial uses from_x/from_y as the center, radius, colors, stops, tile_mode.
/// Sweep uses from_x/from_y as the center, start_angle, end_angle, colors and stops (tile mode is clamp).
enum {
    ADIGA_SKIA_SHADER_RADIAL = 2,
    ADIGA_SKIA_SHADER_SWEEP = 3
};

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

/// Saves the state and begins a layer composited back with `opacity` (0 to 1), an optional 4x5 color matrix
/// (`color_matrix` points to 20 floats in SkColorMatrix order, row-major, or is NULL for none), and an optional Gaussian
/// blur (`blur_sigma_x` and `blur_sigma_y` of 0 or less mean no blur). Pair with adiga_skia_restore.
/// Returns -1 when `canvas` is NULL, a sigma is not finite, or Skia cannot create the filter.
int adiga_skia_save_layer_filtered(adiga_skia_canvas* canvas, float opacity, const float* color_matrix,
                                   float blur_sigma_x, float blur_sigma_y);

/// Decodes PNG, JPEG, WebP, GIF, BMP or ICO bytes into straight RGBA8 pixels (E10-S1-T6). Two functions:
/// adiga_skia_decode_image_size returns the width and height in `out_width` and `out_height`. Then
/// adiga_skia_decode_image writes the pixels into `out_rgba`, which must hold `out_capacity` >= width * height * 4
/// bytes. Both return -1 on undecodable data (including truncated input), a NULL argument, or a buffer that is too small.
int adiga_skia_decode_image_size(const uint8_t* data, size_t length, int32_t* out_width, int32_t* out_height);
int adiga_skia_decode_image(const uint8_t* data, size_t length, uint8_t* out_rgba, size_t out_capacity);

/// Draws the blurred shadow of a path (E10-S1-T7): the path is filled with color (red, green, blue, alpha), moved by
/// (offset_x, offset_y) in local space, and blurred with a Gaussian of `sigma` (0 or less: no blur). The path itself
/// is not drawn. The polygon layout and validation are the same as adiga_skia_draw_polygons.
/// Returns -1 on the same conditions as adiga_skia_draw_polygons, or when offset or sigma is not finite.
int adiga_skia_draw_shadow(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                           const int32_t* closed, int32_t contour_count, int32_t point_count, int32_t even_odd,
                           uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha,
                           float offset_x, float offset_y, float sigma);

/// Draws an RGBA8 straight-alpha image (`width` x `height`, row-major, 4 bytes per pixel, `byte_count` bytes in total)
/// stretched into the destination rectangle (left, top, right, bottom) in local space. Sampling is nearest-neighbour
/// and the image edges are not anti-aliased, matching the software backend. The canvas clip and matrix apply.
/// Returns -1 when `rgba` is NULL, `width` or `height` is not positive, `byte_count` is not width * height * 4,
/// the destination is empty or not finite, or Skia cannot create the image. The pixels are copied, so `rgba` only
/// has to stay valid for the duration of the call.
int adiga_skia_draw_image(adiga_skia_canvas* canvas, const uint8_t* rgba, size_t byte_count,
                          int32_t width, int32_t height, float left, float top, float right, float bottom);

/// Draws an RGBA8 image stretched over the tile rectangle (tile_left, tile_top, tile_right, tile_bottom) and repeated
/// across the area rectangle (area_left, area_top, area_right, area_bottom), in local space. `repeat_x` and `repeat_y`
/// are 0 or 1: a repeating axis tiles, and a non-repeating axis draws the tile once (decal). `quality` is 0 for
/// nearest-neighbour, 1 for bilinear with mipmaps, and 2 for cubic (Mitchell). Painting is clipped to the area, and the
/// canvas clip and matrix apply. Returns -1 for the same invalid inputs as adiga_skia_draw_image, for an area or tile
/// that is empty or not finite, for a repeat or quality value out of range, or when Skia cannot create the shader.
int adiga_skia_draw_image_tiled(adiga_skia_canvas* canvas, const uint8_t* rgba, size_t byte_count,
                                int32_t width, int32_t height,
                                float tile_left, float tile_top, float tile_right, float tile_bottom,
                                float area_left, float area_top, float area_right, float area_bottom,
                                int32_t repeat_x, int32_t repeat_y, int32_t quality);

/// Fills or strokes a path given as polylines (same layout and validation as adiga_skia_clip_polygons).
/// `closed[i]` is 1 when contour i is closed, 0 when open (open contours are only meaningful for strokes).
int adiga_skia_draw_polygons(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                             const int32_t* closed, int32_t contour_count, int32_t point_count,
                             int32_t even_odd, const adiga_skia_paint* paint);

/*
 * Metal (macOS, E10-S2-T1). `device`, `queue` and `texture` are Objective-C object pointers (id<MTLDevice>,
 * id<MTLCommandQueue>, id<MTLTexture>) passed as opaque pointers. The shim retains each one for its own lifetime.
 *
 * A Metal canvas is drawn with the same calls as a raster canvas. adiga_skia_canvas_flush then submits the work to
 * the queue and does not read pixels back. Submit the presenting command buffer on the same queue afterwards, so the
 * drawable is presented after Skia's work.
 */
typedef struct adiga_skia_metal_context adiga_skia_metal_context;

/// Creates a Ganesh Metal context. Returns NULL on failure.
adiga_skia_metal_context* adiga_skia_metal_context_create(const void* device, const void* queue);

/// Destroys the context. Destroy every Metal canvas made from it first.
void adiga_skia_metal_context_destroy(adiga_skia_metal_context* context);

/// Creates a canvas that draws into `texture`, a render target of width x height in MTLPixelFormatBGRA8Unorm.
/// The canvas starts empty and transparent: the texture is not cleared. Returns NULL on failure.
adiga_skia_canvas* adiga_skia_metal_canvas_create(adiga_skia_metal_context* context, const void* texture,
                                                  int32_t width, int32_t height);

/*
 * Direct3D 12 presentation (Windows). The presenter owns a D3D12 device and queue, a DXGI swap chain on `hwnd`, a
 * Skia Ganesh context, and an offscreen render target. Each frame: begin returns a canvas that draws into the
 * offscreen target (resizing it when width x height changes), the caller draws with the usual adiga_skia_* calls,
 * and end submits the Skia work, copies the target into the back buffer and presents.
 *
 * `end` always releases the canvas, even on failure, so the caller must not destroy it or flush it.
 */
typedef struct adiga_d3d_presenter adiga_d3d_presenter;

/// Creates a presenter for the window `hwnd` (an HWND) with an initial size in device pixels. Returns NULL on failure.
adiga_d3d_presenter* adiga_d3d_presenter_create(void* hwnd, int32_t width, int32_t height);

/// Like `adiga_d3d_presenter_create`, but the swap chain is a composition swap chain with premultiplied alpha, set as
/// the content of the framework's visual in `dcomp`. Native visuals beneath it show through where the frame is
/// transparent. `hwnd` is unused (pass NULL). Returns NULL on failure.
typedef struct adiga_dcomp adiga_dcomp;
adiga_d3d_presenter* adiga_d3d_presenter_create_composition(void* hwnd, adiga_dcomp* dcomp, int32_t width,
                                                            int32_t height);

/// A DirectComposition tree for `hwnd`: the framework's visual on top, native visuals beneath. Returns NULL on failure.
/// Create it once per window. It outlives presenters, so a device loss does not disturb the native visuals.
adiga_dcomp* adiga_dcomp_create(void* hwnd);
void adiga_dcomp_destroy(adiga_dcomp* dcomp);

/// The IDCompositionDevice, not reference counted by this call. Valid until `adiga_dcomp_destroy`. Create native visuals
/// with it, since a visual belongs to the device that made it.
void* adiga_dcomp_device(adiga_dcomp* dcomp);

/// Adds `visual` (an IDCompositionVisual made by `adiga_dcomp_device`) beneath the framework's visual. Takes its own
/// reference. Returns a handle above zero, or 0 on failure.
int32_t adiga_dcomp_attach_visual(adiga_dcomp* dcomp, void* visual);
void adiga_dcomp_detach_visual(adiga_dcomp* dcomp, int32_t handle);

/// Moves a native visual to (x, y) in device pixels and clips it to the given rectangle, which is in the visual's own
/// coordinates (before the offset). `visible` 0 hides it. Takes effect at the next commit.
void adiga_dcomp_place_visual(adiga_dcomp* dcomp, int32_t handle, float x, float y, float clip_left, float clip_top,
                              float clip_right, float clip_bottom, int32_t visible);

/// Applies the pending changes. Call it right after the frame's present, so they reach the screen together.
int adiga_dcomp_commit(adiga_dcomp* dcomp);

/// Waits for the GPU to finish and destroys the presenter. Destroy every canvas it returned first.
void adiga_d3d_presenter_destroy(adiga_d3d_presenter* presenter);

/// Returns a canvas that draws into the offscreen target at width x height, or NULL on failure.
adiga_skia_canvas* adiga_d3d_presenter_begin(adiga_d3d_presenter* presenter, int32_t width, int32_t height);

/// Submits the canvas's work, copies the target into the back buffer, and presents. Returns 0 on success, -2 when the
/// device or swap chain failed (for example the device was removed): destroy the presenter and create a new one.
int adiga_d3d_presenter_end(adiga_d3d_presenter* presenter, adiga_skia_canvas* canvas);

/// GPU milliseconds of the most recent frame whose timestamps have been read, or -1 if none. Timing is read without
/// waiting for the GPU, so a value may lag the frame by one or two frames.
double adiga_d3d_presenter_last_gpu_ms(adiga_d3d_presenter* presenter);

/*
 * Text (E12-S2, E12-S3). SkParagraph on Apple platforms; other platforms return -1.
 * `utf8` holds `length` bytes of UTF-8 text. `family` may be NULL for the platform default font. `size` is in points,
 * `weight` on the 100-900 scale, `italic` is 0 or 1. Colors are straight RGBA8.
 */

/// Lays out the text wrapped at `width` and writes the longest line width, the total height and the line count.
/// Returns -1 when an output pointer is NULL, `width` or `size` is not positive and finite, or the text is malformed.
int adiga_skia_measure_text(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, float width, float* out_width, float* out_height, int32_t* out_lines,
                            int32_t max_lines, int32_t align);

/// Draws the text wrapped at `width`, with its top-left corner at the canvas origin in the current matrix.
/// `max_lines` is the line limit (0 for none; past it the text ends in an ellipsis). `align`: 0 start, 1 centre, 2 end.
int adiga_skia_draw_text(adiga_skia_canvas* canvas, const char* utf8, int32_t length, const char* family, float size,
                         int32_t weight, int32_t italic, uint8_t r, uint8_t g, uint8_t b, uint8_t a, float width,
                         int32_t max_lines, int32_t align);

/// One styled piece of a rich paragraph (P4-6). `utf8` points to `length` bytes of UTF-8 and `family` may be NULL for the
/// platform font. The pieces are laid out as one paragraph, in order, so they wrap together.
typedef struct adiga_skia_span {
    const char* utf8;
    int32_t length;
    const char* family;
    float size;
    int32_t weight;
    int32_t italic;
    uint8_t r, g, b, a;
} adiga_skia_span;

/// Lays out the spans as one paragraph wrapped at `width`, like adiga_skia_measure_text. Returns -1 when an output pointer
/// is NULL, `count` is not positive, a span is malformed, or the platform has no text.
int adiga_skia_measure_spans(const adiga_skia_span* spans, int32_t count, float width, float* out_width,
                             float* out_height, int32_t* out_lines, int32_t max_lines, int32_t align);

/// Draws the spans as one paragraph with its top-left corner at the canvas origin, like adiga_skia_draw_text.
int adiga_skia_draw_spans(adiga_skia_canvas* canvas, const adiga_skia_span* spans, int32_t count, float width,
                          int32_t max_lines, int32_t align);

/// Caret position in text wrapped at `width` (multi-line fields, P4-5): writes the caret's x from the left edge and the top
/// of its line. Returns -1 when an output pointer is NULL, `width` is not positive and finite, or the text is malformed.
int adiga_skia_text_wrapped_caret(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                  int32_t italic, float width, int32_t utf16_offset, float* out_x, float* out_y);

/// The UTF-16 offset of the character boundary nearest to (x, y) in text wrapped at `width`.
int adiga_skia_text_wrapped_offset(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                   int32_t italic, float width, float x, float y, int32_t* out_offset);

/// Caret position for single-line text: writes the x of the caret before UTF-16 unit `utf16_offset`, from the left edge.
int adiga_skia_text_caret_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, int32_t utf16_offset, float* out_x);

/// Writes the UTF-16 offset of the character boundary nearest to `x` in single-line text (y is at mid height).
int adiga_skia_text_offset_at_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                int32_t italic, float x, int32_t* out_offset);

#ifdef __cplusplus
}
#endif

#endif /* ADIGA_SKIA_H */
