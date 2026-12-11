#include "adiga_skia.h"

#if defined(ADIGA_SKIA_ENABLED)
// Windows.h defines min and max as macros, which break Skia's own min and max members (for example SkFontParameters).
#if defined(_WIN32) && !defined(NOMINMAX)
#define NOMINMAX
#endif
#include <cmath>
#include <memory>
#include <vector>

#include "include/core/SkBlurTypes.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColor.h"
#include "include/core/SkData.h"
#include "include/core/SkImage.h"
#include "include/core/SkImageInfo.h"
#include "include/core/SkMatrix.h"
#include "include/core/SkSamplingOptions.h"
#include "include/core/SkShader.h"
#include "include/core/SkTileMode.h"
#include "include/core/SkMaskFilter.h"
#include "include/core/SkMatrix.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPath.h"
#include "include/core/SkPixmap.h"
#include "include/core/SkPoint.h"
#include "include/core/SkRRect.h"
#include "include/core/SkRect.h"
#include "include/core/SkSamplingOptions.h"
#include "include/core/SkSurface.h"
#include "include/core/SkColorFilter.h"
#include "include/core/SkMilestone.h"
#if SK_MILESTONE >= 160
#include "include/core/SkPathBuilder.h"
#include "include/effects/SkGradient.h"
#else
#include "include/effects/SkGradientShader.h"
#endif
#include "include/effects/SkImageFilters.h"
#include "include/gpu/ganesh/GrBackendSurface.h"
#include "include/gpu/ganesh/GrContextOptions.h"
#include "include/gpu/ganesh/GrDirectContext.h"
#include "include/gpu/ganesh/SkSurfaceGanesh.h"
#if defined(_WIN32)
// Direct3D 12 comes from the Windows SDK. Skia's D3D headers include windows.h, so they follow it.
#include <d3d12.h>
#include <dxgi1_4.h>
#include <dcomp.h>
#include <dcommon.h>
#include <wrl/client.h>
#include "include/gpu/ganesh/d3d/GrD3DBackendContext.h"
#include "include/gpu/ganesh/d3d/GrD3DBackendSurface.h"
#include "include/gpu/ganesh/d3d/GrD3DDirectContext.h"
#endif
#if defined(__APPLE__)
#include "include/gpu/ganesh/mtl/GrMtlBackendContext.h"
#include "include/gpu/ganesh/mtl/GrMtlBackendSurface.h"
#include "include/gpu/ganesh/mtl/GrMtlDirectContext.h"
#include "include/gpu/ganesh/mtl/GrMtlTypes.h"
#endif
#endif

extern "C" int adiga_skia_probe_green(int width, int height, float x, float y, float w, float h, int px, int py) {
#if defined(ADIGA_SKIA_ENABLED)
    sk_sp<SkSurface> surface = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(width, height));
    if (!surface) {
        return -1;
    }
    SkCanvas* canvas = surface->getCanvas();
    canvas->clear(SK_ColorWHITE);
    SkPaint paint;
    paint.setColor(SK_ColorRED);
    canvas->drawRect(SkRect::MakeXYWH(x, y, w, h), paint);

    SkPixmap pixmap;
    if (!surface->peekPixels(&pixmap)) {
        return -1;
    }
    if (px < 0 || py < 0 || px >= width || py >= height) {
        return -1;
    }
    return SkColorGetG(pixmap.getColor(px, py));
#else
    // Skia is linked only when ADIGA_SKIA_ENABLED is set (macOS and Windows, see Package.swift).
    (void)width; (void)height; (void)x; (void)y; (void)w; (void)h; (void)px; (void)py;
    return -1;
#endif
}

#if defined(ADIGA_SKIA_ENABLED)

struct adiga_skia_metal_context {
    sk_sp<GrDirectContext> ctx;
};

struct adiga_skia_canvas {
    uint8_t* pixels;           // null for a Metal canvas
    int width;
    int height;
    sk_sp<SkSurface> surface;  // premultiplied N32 raster surface, or a BGRA Metal render target
    SkCanvas* canvas;          // owned by surface
    GrDirectContext* direct;   // not owned; set only for a Metal canvas, and only valid while its context lives
    bool opaque;               // every input pixel had alpha 255, so premultiplied and straight pixels are identical
};

namespace {

SkRRect makeRRect(float left, float top, float right, float bottom, const float* radii) {
    SkVector corners[4] = {
        {radii[0], radii[1]}, {radii[2], radii[3]}, {radii[4], radii[5]}, {radii[6], radii[7]},
    };
    SkRRect rrect;
    rrect.setRectRadii(SkRect::MakeLTRB(left, top, right, bottom), corners);
    return rrect;
}

// True when every count is non-negative and the counts together fit in `point_count` points.
bool countsFit(const int32_t* counts, int32_t contour_count, int32_t point_count) {
    int64_t total = 0;
    for (int32_t i = 0; i < contour_count; ++i) {
        if (counts[i] < 0) {
            return false;
        }
        total += counts[i];
    }
    return point_count >= 0 && total <= point_count;
}

// Builds a path from flattened contours. A null `closed` array means every contour is closed.
#if SK_MILESTONE >= 160
SkPath makePath(const float* points, const int32_t* counts, const int32_t* closed,
                int32_t contourCount, bool evenOdd) {
    // Skia m160 builds paths with SkPathBuilder; SkPath is immutable.
    SkPathBuilder builder(evenOdd ? SkPathFillType::kEvenOdd : SkPathFillType::kWinding);
    int32_t p = 0;
    for (int32_t i = 0; i < contourCount; ++i) {
        int32_t count = counts[i];
        for (int32_t j = 0; j < count; ++j) {
            float x = points[2 * p];
            float y = points[2 * p + 1];
            ++p;
            if (j == 0) {
                builder.moveTo(x, y);
            } else {
                builder.lineTo(x, y);
            }
        }
        if (count > 0 && (closed == nullptr || closed[i] != 0)) {
            builder.close();
        }
    }
    return builder.detach();
}
#else
SkPath makePath(const float* points, const int32_t* counts, const int32_t* closed,
                int32_t contourCount, bool evenOdd) {
    SkPath path;
    path.setFillType(evenOdd ? SkPathFillType::kEvenOdd : SkPathFillType::kWinding);
    size_t p = 0;
    for (int32_t i = 0; i < contourCount; ++i) {
        int32_t count = counts[i];
        for (int32_t j = 0; j < count; ++j) {
            float x = points[2 * p];
            float y = points[2 * p + 1];
            ++p;
            if (j == 0) {
                path.moveTo(x, y);
            } else {
                path.lineTo(x, y);
            }
        }
        if (count > 0 && (closed == nullptr || closed[i] != 0)) {
            path.close();
        }
    }
    return path;
}
#endif

SkPaint::Cap mapCap(int32_t cap) {
    switch (cap) {
        case ADIGA_SKIA_CAP_ROUND: return SkPaint::kRound_Cap;
        case ADIGA_SKIA_CAP_SQUARE: return SkPaint::kSquare_Cap;
        default: return SkPaint::kButt_Cap;
    }
}

SkPaint::Join mapJoin(int32_t join) {
    switch (join) {
        case ADIGA_SKIA_JOIN_ROUND: return SkPaint::kRound_Join;
        case ADIGA_SKIA_JOIN_BEVEL: return SkPaint::kBevel_Join;
        default: return SkPaint::kMiter_Join;
    }
}

SkTileMode mapTile(int32_t tile) {
    switch (tile) {
        case ADIGA_SKIA_TILE_REPEAT: return SkTileMode::kRepeat;
        case ADIGA_SKIA_TILE_MIRROR: return SkTileMode::kMirror;
        default: return SkTileMode::kClamp;
    }
}

// Converts an adiga paint to an SkPaint. Returns false when the paint is invalid.
bool makePaint(const adiga_skia_paint* in, SkPaint* out) {
    out->setAntiAlias(in->anti_alias != 0);
    out->setColor(SkColorSetARGB(in->alpha, in->red, in->green, in->blue));
    if (in->blend_mode == ADIGA_SKIA_BLEND_CLEAR) {
        out->setBlendMode(SkBlendMode::kClear);
    }
    if (in->style == ADIGA_SKIA_STYLE_STROKE) {
        out->setStyle(SkPaint::kStroke_Style);
        out->setStrokeWidth(in->stroke_width);
        out->setStrokeCap(mapCap(in->cap));
        out->setStrokeJoin(mapJoin(in->join));
    } else {
        out->setStyle(SkPaint::kFill_Style);
    }
    if (in->shader == ADIGA_SKIA_SHADER_LINEAR || in->shader == ADIGA_SKIA_SHADER_RADIAL ||
        in->shader == ADIGA_SKIA_SHADER_SWEEP) {
        if (in->gradient_count < 1 || in->gradient_colors == nullptr || in->gradient_stops == nullptr) {
            return false;
        }
        // 64-bit product: a 32-bit `4 * count` overflows for large counts and could pass this check.
        if (static_cast<int64_t>(in->gradient_colors_length) < 4 * static_cast<int64_t>(in->gradient_count) ||
            in->gradient_stops_length < in->gradient_count) {
            return false;
        }
        std::vector<SkColor> colors(static_cast<size_t>(in->gradient_count));
        std::vector<SkScalar> stops(static_cast<size_t>(in->gradient_count));
        for (int32_t i = 0; i < in->gradient_count; ++i) {
            const uint8_t* c = in->gradient_colors + 4 * i;
            colors[i] = SkColorSetARGB(c[3], c[0], c[1], c[2]);
            stops[i] = in->gradient_stops[i];
        }
        if (in->gradient_count == 1) {
            out->setColor(colors[0]);
            return true;
        }
        sk_sp<SkShader> shader;
#if SK_MILESTONE >= 160
        // Skia m160 API: colors are SkColor4f and go with positions and a tile mode in one SkGradient.
        std::vector<SkColor4f> colors4f(colors.size());
        for (size_t i = 0; i < colors.size(); ++i) {
            colors4f[i] = SkColor4f::FromColor(colors[i]);
        }
        const SkGradient gradient(
            SkGradient::Colors(SkSpan<const SkColor4f>(colors4f.data(), colors4f.size()),
                               SkSpan<const float>(stops.data(), stops.size()), mapTile(in->tile_mode)),
            SkGradient::Interpolation());
        if (in->shader == ADIGA_SKIA_SHADER_LINEAR) {
            SkPoint pts[2] = {SkPoint::Make(in->from_x, in->from_y), SkPoint::Make(in->to_x, in->to_y)};
            shader = SkShaders::LinearGradient(pts, gradient);
        } else if (in->shader == ADIGA_SKIA_SHADER_RADIAL) {
            // Skia requires a positive radius.
            if (!std::isfinite(in->radius) || in->radius <= 0) {
                return false;
            }
            shader = SkShaders::RadialGradient(SkPoint::Make(in->from_x, in->from_y), in->radius, gradient);
        } else {
            // The contract passes radians, but Skia's sweep angles are degrees. Skia returns null when
            // start >= end. Sweep is always clamped.
            if (!std::isfinite(in->start_angle) || !std::isfinite(in->end_angle) ||
                in->start_angle >= in->end_angle) {
                return false;
            }
            constexpr double kRadiansToDegrees = 180.0 / 3.14159265358979323846;
            shader = SkShaders::SweepGradient(
                SkPoint::Make(in->from_x, in->from_y),
                static_cast<float>(in->start_angle * kRadiansToDegrees),
                static_cast<float>(in->end_angle * kRadiansToDegrees), gradient);
        }
#else
        // Skia m144 API (macOS).
        if (in->shader == ADIGA_SKIA_SHADER_LINEAR) {
            SkPoint pts[2] = {SkPoint::Make(in->from_x, in->from_y), SkPoint::Make(in->to_x, in->to_y)};
            shader = SkGradientShader::MakeLinear(
                pts, colors.data(), stops.data(), in->gradient_count, mapTile(in->tile_mode));
        } else if (in->shader == ADIGA_SKIA_SHADER_RADIAL) {
            // Skia requires a positive radius.
            if (!std::isfinite(in->radius) || in->radius <= 0) {
                return false;
            }
            shader = SkGradientShader::MakeRadial(SkPoint::Make(in->from_x, in->from_y), in->radius,
                                                  colors.data(), stops.data(), in->gradient_count,
                                                  mapTile(in->tile_mode));
        } else {
            // The contract passes radians, but Skia's sweep angles are degrees. Skia returns null when
            // start >= end. Sweep is always clamped.
            if (!std::isfinite(in->start_angle) || !std::isfinite(in->end_angle) ||
                in->start_angle >= in->end_angle) {
                return false;
            }
            constexpr double kRadiansToDegrees = 180.0 / 3.14159265358979323846;
            shader = SkGradientShader::MakeSweep(
                in->from_x, in->from_y, colors.data(), stops.data(), in->gradient_count, SkTileMode::kClamp,
                static_cast<SkScalar>(in->start_angle * kRadiansToDegrees),
                static_cast<SkScalar>(in->end_angle * kRadiansToDegrees), 0, nullptr);
        }
#endif
        if (!shader) {
            return false;
        }
        out->setShader(shader);
    }
    return true;
}

}  // namespace

extern "C" {

adiga_skia_canvas* adiga_skia_canvas_create(uint8_t* rgba, int width, int height) {
    if (rgba == nullptr || width <= 0 || height <= 0) {
        return nullptr;
    }
    sk_sp<SkSurface> surface = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(width, height));
    if (!surface) {
        return nullptr;
    }
    // Fully opaque input (the usual case: an opaque window background) has no straight/premultiplied difference,
    // so both the load and the readback can skip the per-pixel alpha conversion, which dominated the frame cost.
    size_t pixelCount = static_cast<size_t>(width) * static_cast<size_t>(height);
    bool opaque = true;
    for (size_t i = 0; i < pixelCount; ++i) {
        if (rgba[i * 4 + 3] != 255) {
            opaque = false;
            break;
        }
    }
    // Load the caller's pixels into the premultiplied surface.
    SkPixmap source(SkImageInfo::Make(width, height, kRGBA_8888_SkColorType,
                                      opaque ? kPremul_SkAlphaType : kUnpremul_SkAlphaType),
                    rgba, static_cast<size_t>(width) * 4);
    surface->writePixels(source, 0, 0);

    adiga_skia_canvas* canvas =
        new adiga_skia_canvas{rgba, width, height, surface, surface->getCanvas(), nullptr, opaque};
    return canvas;
}

// Converts premultiplied RGBA to straight alpha in place, rounding to nearest. Opaque and fully transparent pixels are
// exact; the rest divide by alpha.
static void unpremultiplyRGBA(uint8_t* pixels, size_t count) {
    for (size_t i = 0; i < count; ++i) {
        uint8_t* p = pixels + 4 * i;
        uint32_t alpha = p[3];
        if (alpha == 255) continue;
        if (alpha == 0) {
            p[0] = p[1] = p[2] = 0;
            continue;
        }
        for (int channel = 0; channel < 3; ++channel) {
            uint32_t value = (static_cast<uint32_t>(p[channel]) * 255 + alpha / 2) / alpha;
            p[channel] = static_cast<uint8_t>(value > 255 ? 255 : value);
        }
    }
}

int adiga_skia_canvas_flush(adiga_skia_canvas* c) {
    if (c == nullptr) {
        return -1;
    }
    if (c->pixels == nullptr) {
        // Metal canvas: submit the queued work. Nothing is read back.
        if (c->direct == nullptr) {
            return -1;
        }
        c->direct->flushAndSubmit();
        return 0;
    }
    // Read back premultiplied: Skia only swizzles here, which is fast. Translucent frames then unpremultiply in a
    // plain loop, because Skia's own premultiplied-to-straight conversion is the slow part (see the opaque path above).
    SkPixmap destination(SkImageInfo::Make(c->width, c->height, kRGBA_8888_SkColorType, kPremul_SkAlphaType),
                         c->pixels, static_cast<size_t>(c->width) * 4);
    if (!c->surface->readPixels(destination, 0, 0)) {
        return -1;
    }
    if (!c->opaque) {
        unpremultiplyRGBA(c->pixels, static_cast<size_t>(c->width) * static_cast<size_t>(c->height));
    }
    return 0;
}

void adiga_skia_canvas_destroy(adiga_skia_canvas* c) {
    if (c == nullptr) {
        return;
    }
    // Release the surface first. The canvas does not own the Metal context, so it is left alone.
    c->surface.reset();
    c->canvas = nullptr;
    c->direct = nullptr;
    delete c;
}

#if defined(__APPLE__)
adiga_skia_metal_context* adiga_skia_metal_context_create(const void* device, const void* queue) {
    if (device == nullptr || queue == nullptr) {
        return nullptr;
    }
    GrMtlBackendContext backend;
    backend.fDevice.retain(device);
    backend.fQueue.retain(queue);
    sk_sp<GrDirectContext> ctx = GrDirectContexts::MakeMetal(backend, GrContextOptions());
    if (!ctx) {
        return nullptr;
    }
    return new adiga_skia_metal_context{std::move(ctx)};
}

void adiga_skia_metal_context_destroy(adiga_skia_metal_context* context) {
    delete context;
}

adiga_skia_canvas* adiga_skia_metal_canvas_create(adiga_skia_metal_context* context, const void* texture,
                                                  int32_t width, int32_t height) {
    if (context == nullptr || context->ctx == nullptr || texture == nullptr || width <= 0 || height <= 0) {
        return nullptr;
    }
    GrMtlTextureInfo info;
    info.fTexture.retain(texture);
    GrBackendRenderTarget target = GrBackendRenderTargets::MakeMtl(width, height, info);
    sk_sp<SkSurface> surface = SkSurfaces::WrapBackendRenderTarget(
        context->ctx.get(), target, kTopLeft_GrSurfaceOrigin, kBGRA_8888_SkColorType, nullptr, nullptr);
    if (!surface) {
        return nullptr;
    }
    return new adiga_skia_canvas{nullptr, width, height, surface, surface->getCanvas(), context->ctx.get(), false};
}
#else  // Metal exists only on Apple; other enabled platforms get stubs that fail.
adiga_skia_metal_context* adiga_skia_metal_context_create(const void* device, const void* queue) {
    (void)device; (void)queue;
    return nullptr;
}
void adiga_skia_metal_context_destroy(adiga_skia_metal_context* context) { delete context; }
adiga_skia_canvas* adiga_skia_metal_canvas_create(adiga_skia_metal_context* context, const void* texture,
                                                  int32_t width, int32_t height) {
    (void)context; (void)texture; (void)width; (void)height;
    return nullptr;
}
#endif

int adiga_skia_save(adiga_skia_canvas* c) {
    if (c == nullptr) return -1;
    c->canvas->save();
    return 0;
}

int adiga_skia_save_layer(adiga_skia_canvas* c, float opacity) {
    if (c == nullptr) return -1;
    float clamped = opacity < 0 ? 0 : (opacity > 1 ? 1 : opacity);
    c->canvas->saveLayerAlphaf(nullptr, clamped);
    return 0;
}

int adiga_skia_save_layer_filtered(adiga_skia_canvas* c, float opacity, const float* color_matrix,
                                   float blur_sigma_x, float blur_sigma_y) {
    if (c == nullptr) return -1;
    if (!std::isfinite(blur_sigma_x) || !std::isfinite(blur_sigma_y)) return -1;
    // NaN opacity becomes fully transparent. Other values are clamped to [0, 1].
    float alpha = std::isnan(opacity) ? 0.0f : (opacity < 0 ? 0.0f : (opacity > 1 ? 1.0f : opacity));
    SkPaint paint;
    paint.setAlphaf(alpha);
    if (color_matrix != nullptr) {
        paint.setColorFilter(SkColorFilters::Matrix(color_matrix));
    }
    if (blur_sigma_x > 0 || blur_sigma_y > 0) {
        // A sigma of 0 or less means no blur on that axis.
        float sx = blur_sigma_x > 0 ? blur_sigma_x : 0.0f;
        float sy = blur_sigma_y > 0 ? blur_sigma_y : 0.0f;
        sk_sp<SkImageFilter> blur = SkImageFilters::Blur(sx, sy, nullptr);
        if (!blur) return -1;
        paint.setImageFilter(std::move(blur));
    }
    c->canvas->saveLayer(SkCanvas::SaveLayerRec(nullptr, &paint, 0));
    return 0;
}

int adiga_skia_restore(adiga_skia_canvas* c) {
    if (c == nullptr) return -1;
    c->canvas->restore();
    return 0;
}

int adiga_skia_translate(adiga_skia_canvas* c, float dx, float dy) {
    if (c == nullptr) return -1;
    c->canvas->translate(dx, dy);
    return 0;
}

int adiga_skia_concat_affine(adiga_skia_canvas* c,
                             float scale_x, float skew_x, float trans_x,
                             float skew_y, float scale_y, float trans_y) {
    if (c == nullptr) return -1;
    c->canvas->concat(SkMatrix::MakeAll(scale_x, skew_x, trans_x, skew_y, scale_y, trans_y, 0, 0, 1));
    return 0;
}

int adiga_skia_clip_rect(adiga_skia_canvas* c, float left, float top, float right, float bottom) {
    if (c == nullptr) return -1;
    // Anti-aliased, so clipped edges (rounded corners in particular) are smooth.
    c->canvas->clipRect(SkRect::MakeLTRB(left, top, right, bottom), true);
    return 0;
}

int adiga_skia_clip_rrect(adiga_skia_canvas* c, float left, float top, float right, float bottom,
                          const float* radii) {
    if (c == nullptr || radii == nullptr) return -1;
    c->canvas->clipRRect(makeRRect(left, top, right, bottom, radii), true);
    return 0;
}

int adiga_skia_clip_polygons(adiga_skia_canvas* c, const float* points, const int32_t* counts,
                             int32_t contour_count, int32_t point_count, int32_t even_odd) {
    if (c == nullptr || (contour_count > 0 && (points == nullptr || counts == nullptr))) return -1;
    if (contour_count > 0 && !countsFit(counts, contour_count, point_count)) return -1;
    c->canvas->clipPath(makePath(points, counts, nullptr, contour_count, even_odd != 0), true);
    return 0;
}

int adiga_skia_draw_color(adiga_skia_canvas* c, uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha) {
    if (c == nullptr) return -1;
    c->canvas->drawColor(SkColor4f{red / 255.0f, green / 255.0f, blue / 255.0f, alpha / 255.0f});
    return 0;
}

int adiga_skia_draw_rect(adiga_skia_canvas* c, float left, float top, float right, float bottom,
                         const adiga_skia_paint* paint) {
    if (c == nullptr || paint == nullptr) return -1;
    SkPaint p;
    if (!makePaint(paint, &p)) return -1;
    c->canvas->drawRect(SkRect::MakeLTRB(left, top, right, bottom), p);
    return 0;
}

int adiga_skia_draw_rrect(adiga_skia_canvas* c, float left, float top, float right, float bottom,
                          const float* radii, const adiga_skia_paint* paint) {
    if (c == nullptr || radii == nullptr || paint == nullptr) return -1;
    SkPaint p;
    if (!makePaint(paint, &p)) return -1;
    // Drawn as a path: Skia's analytic rrect fast path gives noticeably lower edge coverage at corners
    // than its path rasterizer, which the software backend's coverage matches more closely.
#if SK_MILESTONE >= 160
    SkPathBuilder builder;
    builder.addRRect(makeRRect(left, top, right, bottom, radii));
    SkPath path = builder.detach();
#else
    SkPath path;
    path.addRRect(makeRRect(left, top, right, bottom, radii));
#endif
    c->canvas->drawPath(path, p);
    return 0;
}

int adiga_skia_draw_polygons(adiga_skia_canvas* c, const float* points, const int32_t* counts,
                             const int32_t* closed, int32_t contour_count, int32_t point_count,
                             int32_t even_odd, const adiga_skia_paint* paint) {
    if (c == nullptr || paint == nullptr || (contour_count > 0 && (points == nullptr || counts == nullptr || closed == nullptr))) {
        return -1;
    }
    if (contour_count > 0 && !countsFit(counts, contour_count, point_count)) return -1;
    SkPaint p;
    if (!makePaint(paint, &p)) return -1;
    c->canvas->drawPath(makePath(points, counts, closed, contour_count, even_odd != 0), p);
    return 0;
}

int adiga_skia_draw_shadow(adiga_skia_canvas* c, const float* points, const int32_t* counts,
                           const int32_t* closed, int32_t contour_count, int32_t point_count, int32_t even_odd,
                           uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha,
                           float offset_x, float offset_y, float sigma) {
    if (c == nullptr || (contour_count > 0 && (points == nullptr || counts == nullptr || closed == nullptr))) {
        return -1;
    }
    if (contour_count > 0 && !countsFit(counts, contour_count, point_count)) return -1;
    if (!std::isfinite(offset_x) || !std::isfinite(offset_y) || !std::isfinite(sigma)) return -1;
    SkPaint p;
    p.setStyle(SkPaint::kFill_Style);
    p.setAntiAlias(true);
    p.setColor(SkColorSetARGB(alpha, red, green, blue));
    if (sigma > 0) {
        // Blur with Skia's mask filter. Sigma is the Gaussian standard deviation in local space.
        sk_sp<SkMaskFilter> blur = SkMaskFilter::MakeBlur(kNormal_SkBlurStyle, sigma);
        if (!blur) return -1;
        p.setMaskFilter(std::move(blur));
    }
    // Only the translated shadow is drawn. The path itself is not drawn.
    c->canvas->save();
    c->canvas->translate(offset_x, offset_y);
    c->canvas->drawPath(makePath(points, counts, closed, contour_count, even_odd != 0), p);
    c->canvas->restore();
    return 0;
}

int adiga_skia_draw_image(adiga_skia_canvas* c, const uint8_t* rgba, size_t byte_count,
                          int32_t width, int32_t height, float left, float top, float right, float bottom) {
    if (c == nullptr || rgba == nullptr || width <= 0 || height <= 0) return -1;
    // Both sides are positive int32 values, so the product fits in uint64_t even times 4.
    uint64_t expected_bytes = static_cast<uint64_t>(width) * static_cast<uint64_t>(height) * 4;
    if (static_cast<uint64_t>(byte_count) != expected_bytes) return -1;
    if (!std::isfinite(left) || !std::isfinite(top) || !std::isfinite(right) || !std::isfinite(bottom)) return -1;
    if (right <= left || bottom <= top) return -1;
    // SkData copies the pixels, so the caller's buffer only needs to be valid for this call.
    sk_sp<SkData> data = SkData::MakeWithCopy(rgba, byte_count);
    sk_sp<SkImage> image = SkImages::RasterFromData(
        SkImageInfo::Make(width, height, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType), data,
        static_cast<size_t>(width) * 4);
    if (!image) return -1;
    SkPaint p;
    p.setAntiAlias(false);
    // The 6-argument drawImageRect takes the source rect first, so the whole image is the source.
    c->canvas->drawImageRect(image, SkRect::MakeWH(width, height), SkRect::MakeLTRB(left, top, right, bottom),
                             SkSamplingOptions(SkFilterMode::kNearest), &p, SkCanvas::kStrict_SrcRectConstraint);
    return 0;
}

int adiga_skia_draw_image_tiled(adiga_skia_canvas* c, const uint8_t* rgba, size_t byte_count,
                                int32_t width, int32_t height,
                                float tile_left, float tile_top, float tile_right, float tile_bottom,
                                float area_left, float area_top, float area_right, float area_bottom,
                                int32_t repeat_x, int32_t repeat_y, int32_t quality) {
    if (c == nullptr || rgba == nullptr || width <= 0 || height <= 0) return -1;
    uint64_t expected_bytes = static_cast<uint64_t>(width) * static_cast<uint64_t>(height) * 4;
    if (static_cast<uint64_t>(byte_count) != expected_bytes) return -1;
    const float values[] = {tile_left, tile_top, tile_right, tile_bottom, area_left, area_top, area_right, area_bottom};
    for (float v : values) {
        if (!std::isfinite(v)) return -1;
    }
    if (tile_right <= tile_left || tile_bottom <= tile_top) return -1;
    if (area_right <= area_left || area_bottom <= area_top) return -1;
    if ((repeat_x != 0 && repeat_x != 1) || (repeat_y != 0 && repeat_y != 1)) return -1;
    if (quality < 0 || quality > 2) return -1;

    sk_sp<SkData> data = SkData::MakeWithCopy(rgba, byte_count);
    sk_sp<SkImage> image = SkImages::RasterFromData(
        SkImageInfo::Make(width, height, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType), data,
        static_cast<size_t>(width) * 4);
    if (!image) return -1;

    // Nearest is sharp; linear with mipmaps is smooth when reduced; Mitchell is the smoothest enlargement.
    SkSamplingOptions sampling = quality == 0   ? SkSamplingOptions(SkFilterMode::kNearest)
                                 : quality == 1 ? SkSamplingOptions(SkFilterMode::kLinear, SkMipmapMode::kLinear)
                                                : SkSamplingOptions(SkCubicResampler::Mitchell());
    // A repeating axis tiles; a non-repeating axis is decal, so pixels outside the tile stay transparent.
    SkTileMode tile_x = repeat_x ? SkTileMode::kRepeat : SkTileMode::kDecal;
    SkTileMode tile_y = repeat_y ? SkTileMode::kRepeat : SkTileMode::kDecal;
    // Maps the image's pixels onto one tile.
    SkMatrix to_tile = SkMatrix::MakeRectToRect(SkRect::MakeWH(width, height),
                                                SkRect::MakeLTRB(tile_left, tile_top, tile_right, tile_bottom),
                                                SkMatrix::kFill_ScaleToFit);
    sk_sp<SkShader> shader = image->makeShader(tile_x, tile_y, sampling, &to_tile);
    if (!shader) return -1;

    SkPaint p;
    p.setAntiAlias(false);
    p.setShader(std::move(shader));
    c->canvas->drawRect(SkRect::MakeLTRB(area_left, area_top, area_right, area_bottom), p);
    return 0;
}

}  // extern "C"

#if defined(_WIN32)
// Direct3D 12 presentation (Windows). Skia draws into an offscreen render target that this file owns. Each frame the
// target is copied into the swap chain's back buffer and presented. The queue orders Skia's submissions before the
// copy, and a fence keeps the copy's command allocator from being reused while the GPU still reads it.
namespace {

// Skia needs a reference for each resource and an opaque allocation token. Plain committed resources are enough.
class AdigaD3DAlloc : public GrD3DAlloc {};

class AdigaD3DAllocator : public GrD3DMemoryAllocator {
public:
    explicit AdigaD3DAllocator(ID3D12Device* device) : fDevice(device) {}

    gr_cp<ID3D12Resource> createResource(D3D12_HEAP_TYPE heapType, const D3D12_RESOURCE_DESC* desc,
                                         D3D12_RESOURCE_STATES initialState, sk_sp<GrD3DAlloc>* allocation,
                                         const D3D12_CLEAR_VALUE* clearValue) override {
        D3D12_HEAP_PROPERTIES heap{};
        heap.Type = heapType;
        ID3D12Resource* resource = nullptr;
        if (FAILED(fDevice->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, desc, initialState, clearValue,
                                                    IID_PPV_ARGS(&resource)))) {
            return gr_cp<ID3D12Resource>();
        }
        if (allocation) {
            *allocation = sk_sp<GrD3DAlloc>(new AdigaD3DAlloc());
        }
        return gr_cp<ID3D12Resource>(resource);  // adopts the reference CreateCommittedResource returned
    }

    gr_cp<ID3D12Resource> createAliasingResource(sk_sp<GrD3DAlloc>&, uint64_t, const D3D12_RESOURCE_DESC*,
                                                 D3D12_RESOURCE_STATES, const D3D12_CLEAR_VALUE*) override {
        return gr_cp<ID3D12Resource>();
    }

private:
    ID3D12Device* fDevice;  // the presenter's context holds the device, so it outlives this allocator
};

constexpr DXGI_FORMAT kD3DFormat = DXGI_FORMAT_R8G8B8A8_UNORM;
constexpr UINT kD3DBufferCount = 2;

}  // namespace

// DirectComposition tree for a window whose native content sits beneath the framework's own. The root holds the
// framework's visual (the presenter's swap chain, premultiplied alpha) on top, and the native visuals below it. It is
// separate from the presenter so a device loss, which rebuilds the presenter, leaves the native visuals alone.
struct adiga_dcomp {
    Microsoft::WRL::ComPtr<IDCompositionDevice> device;
    Microsoft::WRL::ComPtr<IDCompositionTarget> target;
    Microsoft::WRL::ComPtr<IDCompositionVisual> root;
    Microsoft::WRL::ComPtr<IDCompositionVisual> adiga;
    // Handle n is index n - 1. A detached slot is null and is not reused, so a stale handle never reaches a new visual.
    std::vector<Microsoft::WRL::ComPtr<IDCompositionVisual>> natives;
};

struct adiga_d3d_presenter {
    Microsoft::WRL::ComPtr<IDXGIAdapter1> adapter;
    Microsoft::WRL::ComPtr<ID3D12Device> device;
    Microsoft::WRL::ComPtr<ID3D12CommandQueue> queue;
    Microsoft::WRL::ComPtr<IDXGISwapChain3> swapChain;
    Microsoft::WRL::ComPtr<ID3D12CommandAllocator> allocator;
    Microsoft::WRL::ComPtr<ID3D12GraphicsCommandList> list;
    Microsoft::WRL::ComPtr<ID3D12Fence> fence;
    HANDLE fenceEvent = nullptr;
    UINT64 fenceValue = 0;
    Microsoft::WRL::ComPtr<ID3D12Resource> offscreen;
    int32_t width = 0;
    int32_t height = 0;
    // GPU timing (optional). Two slots alternate by frame: a slot's start stamp is recorded on its own list, and the
    // slot is reused only after the GPU has finished its frame, so timing never blocks a frame.
    bool timingReady = false;
    uint64_t frameIndex = 0;
    Microsoft::WRL::ComPtr<ID3D12CommandAllocator> timingAllocators[2];
    Microsoft::WRL::ComPtr<ID3D12GraphicsCommandList> timingLists[2];
    Microsoft::WRL::ComPtr<ID3D12QueryHeap> queryHeap;      // 4 timestamps: slot s uses entries 2s and 2s+1
    Microsoft::WRL::ComPtr<ID3D12Resource> readback;        // 4 UINT64 values: slot s at byte offset 16s
    UINT64 timestampFrequency = 0;
    bool slotStarted[2] = {false, false};   // this frame's start stamp was recorded
    bool slotWritten[2] = {false, false};   // the slot's stamps were resolved and wait to be read
    UINT64 slotFence[2] = {0, 0};           // fence value that signals the slot's frame is finished
    double lastGpuMilliseconds = -1;
    // Declared last so it is destroyed first, while the COM objects above are still alive.
    sk_sp<GrDirectContext> direct;

    ~adiga_d3d_presenter() {
        if (fenceEvent != nullptr) {
            CloseHandle(fenceEvent);
        }
    }
};

namespace {

// Blocks until the last submitted frame has finished on the GPU.
void waitForGpu(adiga_d3d_presenter* p) {
    if (p->fence->GetCompletedValue() < p->fenceValue) {
        // If the device was removed the event never fires, so only wait when the fence could be armed.
        if (SUCCEEDED(p->fence->SetEventOnCompletion(p->fenceValue, p->fenceEvent))) {
            WaitForSingleObject(p->fenceEvent, INFINITE);
        }
    }
}

bool createOffscreen(adiga_d3d_presenter* p, int32_t width, int32_t height) {
    D3D12_RESOURCE_DESC desc{};
    desc.Dimension = D3D12_RESOURCE_DIMENSION_TEXTURE2D;
    desc.Width = static_cast<UINT64>(width);
    desc.Height = static_cast<UINT>(height);
    desc.DepthOrArraySize = 1;
    desc.MipLevels = 1;
    desc.Format = kD3DFormat;
    desc.SampleDesc.Count = 1;
    desc.Flags = D3D12_RESOURCE_FLAG_ALLOW_RENDER_TARGET;
    D3D12_HEAP_PROPERTIES heap{};
    heap.Type = D3D12_HEAP_TYPE_DEFAULT;
    return SUCCEEDED(p->device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc,
                                                        D3D12_RESOURCE_STATE_RENDER_TARGET, nullptr,
                                                        IID_PPV_ARGS(&p->offscreen)));
}

// Creates the timestamp query heap, its readback buffer and the per-slot lists. Failure leaves timing off.
void setupTiming(adiga_d3d_presenter* p) {
    D3D12_QUERY_HEAP_DESC heapDesc{};
    heapDesc.Type = D3D12_QUERY_HEAP_TYPE_TIMESTAMP;
    heapDesc.Count = 4;
    if (FAILED(p->device->CreateQueryHeap(&heapDesc, IID_PPV_ARGS(&p->queryHeap)))) return;
    if (FAILED(p->queue->GetTimestampFrequency(&p->timestampFrequency)) || p->timestampFrequency == 0) return;
    D3D12_RESOURCE_DESC desc{};
    desc.Dimension = D3D12_RESOURCE_DIMENSION_BUFFER;
    desc.Width = 4 * sizeof(UINT64);
    desc.Height = 1;
    desc.DepthOrArraySize = 1;
    desc.MipLevels = 1;
    desc.Format = DXGI_FORMAT_UNKNOWN;
    desc.SampleDesc.Count = 1;
    desc.Layout = D3D12_TEXTURE_LAYOUT_ROW_MAJOR;
    D3D12_HEAP_PROPERTIES heap{};
    heap.Type = D3D12_HEAP_TYPE_READBACK;
    if (FAILED(p->device->CreateCommittedResource(&heap, D3D12_HEAP_FLAG_NONE, &desc,
                                                  D3D12_RESOURCE_STATE_COPY_DEST, nullptr,
                                                  IID_PPV_ARGS(&p->readback)))) {
        return;
    }
    for (int i = 0; i < 2; ++i) {
        if (FAILED(p->device->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT,
                                                     IID_PPV_ARGS(&p->timingAllocators[i]))) ||
            FAILED(p->device->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, p->timingAllocators[i].Get(),
                                                nullptr, IID_PPV_ARGS(&p->timingLists[i])))) {
            return;
        }
        p->timingLists[i]->Close();
    }
    p->timingReady = true;
}

// Reads a slot's stamps after the GPU has finished its frame.
void readGpuTiming(adiga_d3d_presenter* p, int slot) {
    if (!p->slotWritten[slot]) return;
    p->slotWritten[slot] = false;
    D3D12_RANGE range{static_cast<SIZE_T>(16 * slot), static_cast<SIZE_T>(16 * slot + 2 * sizeof(UINT64))};
    UINT64* stamps = nullptr;
    if (FAILED(p->readback->Map(0, &range, reinterpret_cast<void**>(&stamps)))) return;
    UINT64 start = stamps[2 * slot];
    UINT64 end = stamps[2 * slot + 1];
    D3D12_RANGE written{0, 0};
    p->readback->Unmap(0, &written);
    if (end > start) {
        p->lastGpuMilliseconds = static_cast<double>(end - start) * 1000.0 / static_cast<double>(p->timestampFrequency);
    }
}

void transition(ID3D12GraphicsCommandList* list, ID3D12Resource* resource, D3D12_RESOURCE_STATES before,
                D3D12_RESOURCE_STATES after) {
    D3D12_RESOURCE_BARRIER barrier{};
    barrier.Type = D3D12_RESOURCE_BARRIER_TYPE_TRANSITION;
    barrier.Transition.pResource = resource;
    barrier.Transition.Subresource = D3D12_RESOURCE_BARRIER_ALL_SUBRESOURCES;
    barrier.Transition.StateBefore = before;
    barrier.Transition.StateAfter = after;
    list->ResourceBarrier(1, &barrier);
}

// Resizes the offscreen target and the swap chain when the surface size changes.
bool resize(adiga_d3d_presenter* p, int32_t width, int32_t height) {
    if (width == p->width && height == p->height && p->offscreen) {
        return true;
    }
    waitForGpu(p);
    p->offscreen.Reset();
    if (!createOffscreen(p, width, height)) {
        return false;
    }
    if (FAILED(p->swapChain->ResizeBuffers(0, static_cast<UINT>(width), static_cast<UINT>(height),
                                           DXGI_FORMAT_UNKNOWN, 0))) {
        return false;
    }
    p->width = width;
    p->height = height;
    return true;
}

}  // namespace

extern "C" {

adiga_d3d_presenter* adiga_d3d_presenter_create(void* hwnd, int32_t width, int32_t height) {
    return adiga_d3d_presenter_create_composition(hwnd, nullptr, width, height);
}

adiga_d3d_presenter* adiga_d3d_presenter_create_composition(void* hwnd, adiga_dcomp* dcomp, int32_t width,
                                                            int32_t height) {
    if ((hwnd == nullptr && dcomp == nullptr) || width <= 0 || height <= 0) {
        return nullptr;
    }
    std::unique_ptr<adiga_d3d_presenter> p(new adiga_d3d_presenter());
    Microsoft::WRL::ComPtr<IDXGIFactory4> factory;
    if (FAILED(CreateDXGIFactory1(IID_PPV_ARGS(&factory)))) return nullptr;
    if (FAILED(factory->EnumAdapters1(0, &p->adapter))) return nullptr;
    if (FAILED(D3D12CreateDevice(p->adapter.Get(), D3D_FEATURE_LEVEL_11_0, IID_PPV_ARGS(&p->device)))) {
        return nullptr;
    }
    D3D12_COMMAND_QUEUE_DESC queueDesc{};
    queueDesc.Type = D3D12_COMMAND_LIST_TYPE_DIRECT;
    if (FAILED(p->device->CreateCommandQueue(&queueDesc, IID_PPV_ARGS(&p->queue)))) return nullptr;

    DXGI_SWAP_CHAIN_DESC1 swapDesc{};
    swapDesc.Width = static_cast<UINT>(width);
    swapDesc.Height = static_cast<UINT>(height);
    swapDesc.Format = kD3DFormat;
    swapDesc.BufferUsage = DXGI_USAGE_RENDER_TARGET_OUTPUT;
    swapDesc.BufferCount = kD3DBufferCount;
    swapDesc.SampleDesc.Count = 1;
    swapDesc.SwapEffect = DXGI_SWAP_EFFECT_FLIP_DISCARD;
    Microsoft::WRL::ComPtr<IDXGISwapChain1> swap1;
    if (dcomp != nullptr) {
        // A composition swap chain has no window. It is the content of the framework's visual, and its alpha is
        // premultiplied, so what the frame leaves transparent shows the native visuals beneath.
        swapDesc.Scaling = DXGI_SCALING_STRETCH;
        swapDesc.AlphaMode = DXGI_ALPHA_MODE_PREMULTIPLIED;
        if (FAILED(factory->CreateSwapChainForComposition(p->queue.Get(), &swapDesc, nullptr, &swap1))) {
            return nullptr;
        }
        if (FAILED(dcomp->adiga->SetContent(swap1.Get()))) return nullptr;
        dcomp->device->Commit();
    } else {
        HWND window = static_cast<HWND>(hwnd);
        if (FAILED(factory->CreateSwapChainForHwnd(p->queue.Get(), window, &swapDesc, nullptr, nullptr, &swap1))) {
            return nullptr;
        }
        factory->MakeWindowAssociation(window, DXGI_MWA_NO_ALT_ENTER);
    }
    if (FAILED(swap1.As(&p->swapChain))) return nullptr;

    if (FAILED(p->device->CreateCommandAllocator(D3D12_COMMAND_LIST_TYPE_DIRECT, IID_PPV_ARGS(&p->allocator)))) {
        return nullptr;
    }
    if (FAILED(p->device->CreateCommandList(0, D3D12_COMMAND_LIST_TYPE_DIRECT, p->allocator.Get(), nullptr,
                                            IID_PPV_ARGS(&p->list)))) {
        return nullptr;
    }
    p->list->Close();  // created open; each frame resets it before recording
    if (FAILED(p->device->CreateFence(0, D3D12_FENCE_FLAG_NONE, IID_PPV_ARGS(&p->fence)))) return nullptr;
    p->fenceEvent = CreateEventW(nullptr, FALSE, FALSE, nullptr);
    if (p->fenceEvent == nullptr) return nullptr;
    if (!createOffscreen(p.get(), width, height)) return nullptr;
    setupTiming(p.get());
    p->width = width;
    p->height = height;

    // The Skia context shares the presenter's adapter, device and queue. `retain` adds a reference for Skia, which
    // releases its own when the context is destroyed. (`gr_cp(ptr)` would adopt the reference without adding one, so
    // Skia's release would leave the presenter's objects with a count that is too low.)
    GrD3DBackendContext backend;
    backend.fAdapter.retain(p->adapter.Get());
    backend.fDevice.retain(p->device.Get());
    backend.fQueue.retain(p->queue.Get());
    backend.fMemoryAllocator = sk_sp<GrD3DMemoryAllocator>(new AdigaD3DAllocator(p->device.Get()));
    p->direct = GrDirectContexts::MakeD3D(backend);
    if (!p->direct) return nullptr;
    return p.release();
}

adiga_dcomp* adiga_dcomp_create(void* hwnd) {
    if (hwnd == nullptr) return nullptr;
    std::unique_ptr<adiga_dcomp> d(new adiga_dcomp());
    // No rendering device: this device only builds the visual tree. The content of each visual comes from swap chains
    // that their owners create on their own devices.
    if (FAILED(DCompositionCreateDevice(nullptr, IID_PPV_ARGS(&d->device)))) return nullptr;
    if (FAILED(d->device->CreateTargetForHwnd(static_cast<HWND>(hwnd), TRUE, &d->target))) return nullptr;
    if (FAILED(d->device->CreateVisual(&d->root))) return nullptr;
    if (FAILED(d->device->CreateVisual(&d->adiga))) return nullptr;
    if (FAILED(d->root->AddVisual(d->adiga.Get(), TRUE, nullptr))) return nullptr;
    if (FAILED(d->target->SetRoot(d->root.Get()))) return nullptr;
    if (FAILED(d->device->Commit())) return nullptr;
    return d.release();
}

void adiga_dcomp_destroy(adiga_dcomp* d) {
    delete d;
}

void* adiga_dcomp_device(adiga_dcomp* d) {
    return d == nullptr ? nullptr : static_cast<void*>(d->device.Get());
}

int32_t adiga_dcomp_attach_visual(adiga_dcomp* d, void* visual) {
    if (d == nullptr || visual == nullptr) return 0;
    IDCompositionVisual* v = static_cast<IDCompositionVisual*>(visual);
    // Inserted below the framework's visual, so the framework's pixels cover it.
    if (FAILED(d->root->AddVisual(v, FALSE, d->adiga.Get()))) return 0;
    d->natives.emplace_back(v);  // takes its own reference
    return static_cast<int32_t>(d->natives.size());
}

void adiga_dcomp_detach_visual(adiga_dcomp* d, int32_t handle) {
    if (d == nullptr || handle < 1 || static_cast<size_t>(handle) > d->natives.size()) return;
    auto& slot = d->natives[static_cast<size_t>(handle) - 1];
    if (slot) {
        d->root->RemoveVisual(slot.Get());
        slot.Reset();
    }
}

void adiga_dcomp_place_visual(adiga_dcomp* d, int32_t handle, float x, float y, float clip_left, float clip_top,
                              float clip_right, float clip_bottom, int32_t visible) {
    if (d == nullptr || handle < 1 || static_cast<size_t>(handle) > d->natives.size()) return;
    auto& slot = d->natives[static_cast<size_t>(handle) - 1];
    if (!slot) return;
    // A hidden visual gets an empty clip, so nothing of it shows.
    D2D_RECT_F clip = visible != 0 ? D2D_RECT_F{clip_left, clip_top, clip_right, clip_bottom}
                                   : D2D_RECT_F{0.0f, 0.0f, 0.0f, 0.0f};
    slot->SetOffsetX(x);
    slot->SetOffsetY(y);
    slot->SetClip(clip);
}

int adiga_dcomp_commit(adiga_dcomp* d) {
    if (d == nullptr) return -1;
    return FAILED(d->device->Commit()) ? -1 : 0;
}

void adiga_d3d_presenter_destroy(adiga_d3d_presenter* p) {
    if (p == nullptr) return;
    // Make sure no submitted work still uses the objects, then release them (the context goes first).
    waitForGpu(p);
    delete p;
}

adiga_skia_canvas* adiga_d3d_presenter_begin(adiga_d3d_presenter* p, int32_t width, int32_t height) {
    if (p == nullptr || width <= 0 || height <= 0 || !resize(p, width, height)) {
        return nullptr;
    }
    // Start stamp on this frame's slot, recorded before Skia's work. The slot is free when its previous frame has
    // finished on the GPU, which is checked without waiting.
    int slot = static_cast<int>(p->frameIndex % 2);
    p->frameIndex++;
    p->slotStarted[slot] = false;
    if (p->timingReady && p->fence->GetCompletedValue() >= p->slotFence[slot]) {
        readGpuTiming(p, slot);
        ID3D12GraphicsCommandList* list = p->timingLists[slot].Get();
        if (SUCCEEDED(p->timingAllocators[slot]->Reset()) && SUCCEEDED(list->Reset(p->timingAllocators[slot].Get(), nullptr))) {
            list->EndQuery(p->queryHeap.Get(), D3D12_QUERY_TYPE_TIMESTAMP, static_cast<UINT>(2 * slot));
            if (SUCCEEDED(list->Close())) {
                ID3D12CommandList* lists[] = {list};
                p->queue->ExecuteCommandLists(1, lists);
                p->slotStarted[slot] = true;
            }
        }
    }
    // The info adopts one reference. Skia's render target takes its own copy, so release this one after wrapping.
    p->offscreen->AddRef();
    GrD3DTextureResourceInfo info(p->offscreen.Get(), nullptr, D3D12_RESOURCE_STATE_RENDER_TARGET, kD3DFormat, 1, 1,
                                  DXGI_STANDARD_MULTISAMPLE_QUALITY_PATTERN);
    GrBackendRenderTarget target = GrBackendRenderTargets::MakeD3D(width, height, info);
    sk_sp<SkSurface> surface = SkSurfaces::WrapBackendRenderTarget(
        p->direct.get(), target, kTopLeft_GrSurfaceOrigin, kRGBA_8888_SkColorType, nullptr, nullptr);
    if (!surface) {
        return nullptr;
    }
    return new adiga_skia_canvas{nullptr, width, height, surface, surface->getCanvas(), p->direct.get(), false};
}

double adiga_d3d_presenter_last_gpu_ms(adiga_d3d_presenter* p) {
    return p == nullptr ? -1 : p->lastGpuMilliseconds;
}

int adiga_d3d_presenter_end(adiga_d3d_presenter* p, adiga_skia_canvas* canvas) {
    if (p == nullptr || canvas == nullptr) {
        adiga_skia_canvas_destroy(canvas);
        return -1;
    }
    // Submit Skia's work to the queue, then release the canvas and its render target wrapper.
    p->direct->flushAndSubmit();
    adiga_skia_canvas_destroy(canvas);

    // The previous frame must finish before the allocator and list are reused.
    waitForGpu(p);
    Microsoft::WRL::ComPtr<ID3D12Resource> back;
    if (FAILED(p->swapChain->GetBuffer(p->swapChain->GetCurrentBackBufferIndex(), IID_PPV_ARGS(&back)))) {
        return -2;
    }
    if (FAILED(p->allocator->Reset()) || FAILED(p->list->Reset(p->allocator.Get(), nullptr))) {
        return -2;
    }
    transition(p->list.Get(), p->offscreen.Get(), D3D12_RESOURCE_STATE_RENDER_TARGET, D3D12_RESOURCE_STATE_COPY_SOURCE);
    transition(p->list.Get(), back.Get(), D3D12_RESOURCE_STATE_PRESENT, D3D12_RESOURCE_STATE_COPY_DEST);
    p->list->CopyResource(back.Get(), p->offscreen.Get());
    transition(p->list.Get(), p->offscreen.Get(), D3D12_RESOURCE_STATE_COPY_SOURCE, D3D12_RESOURCE_STATE_RENDER_TARGET);
    transition(p->list.Get(), back.Get(), D3D12_RESOURCE_STATE_COPY_DEST, D3D12_RESOURCE_STATE_PRESENT);
    // The slot of this frame: its start stamp is in the slot, recorded in begin for the same frame index.
    int slot = static_cast<int>((p->frameIndex + 1) % 2);
    if (p->slotStarted[slot]) {
        // End stamp after the copy, then resolve this slot's two stamps into the readback buffer.
        p->list->EndQuery(p->queryHeap.Get(), D3D12_QUERY_TYPE_TIMESTAMP, static_cast<UINT>(2 * slot + 1));
        p->list->ResolveQueryData(p->queryHeap.Get(), D3D12_QUERY_TYPE_TIMESTAMP, static_cast<UINT>(2 * slot), 2,
                                  p->readback.Get(), 16 * slot);
        p->slotWritten[slot] = true;
        p->slotStarted[slot] = false;
        p->slotFence[slot] = p->fenceValue + 1;  // the value this frame's Signal below will reach
    }
    if (FAILED(p->list->Close())) return -2;

    ID3D12CommandList* lists[] = {p->list.Get()};
    p->queue->ExecuteCommandLists(1, lists);
    HRESULT presented = p->swapChain->Present(0, 0);
    p->queue->Signal(p->fence.Get(), ++p->fenceValue);
    // Present fails when the device is removed or reset. The frame is lost, and the caller must rebuild.
    return FAILED(presented) ? -2 : 0;
}

}  // extern "C"
#endif  // defined(_WIN32)

// Text (E12-S2, E12-S3): SkParagraph with the platform font manager (CoreText on Apple, DirectWrite on Windows,
// FontConfig with FreeType on Linux). The paragraph headers include private Skia headers from src/, which
// scripts/skia/fetch-skia.sh copies into the artifact bundle on Apple. On Windows the headers come from
// ThirdParty/skia/windows-shared/modules/skparagraph, and on Linux from ThirdParty/skia/Linux/modules/skparagraph.
#if defined(__APPLE__) || defined(_WIN32) || defined(__linux__)
#if defined(__APPLE__)
#include "include/ports/SkFontMgr_mac_ct.h"
#elif defined(_WIN32)
#include "include/ports/SkTypeface_win.h"
#else
#include "include/ports/SkFontMgr_fontconfig.h"
#include "include/ports/SkFontScanner_FreeType.h"
#endif
#if SK_MILESTONE >= 160
#include "modules/skunicode/include/SkUnicode_icu.h"
#endif
#include "modules/skparagraph/include/FontCollection.h"
#include "modules/skparagraph/include/Paragraph.h"
#include "modules/skparagraph/include/ParagraphBuilder.h"

namespace {

// Layout width for single-line text: wide enough that no line wraps.
constexpr float kAdigaUnboundedTextWidth = 1000000.0f;

sk_sp<skia::textlayout::FontCollection> adigaFontCollection() {
    static sk_sp<skia::textlayout::FontCollection> collection = [] {
        auto fonts = sk_make_sp<skia::textlayout::FontCollection>();
#if defined(__APPLE__)
        fonts->setDefaultFontManager(SkFontMgr_New_CoreText(nullptr));
#elif defined(_WIN32)
        fonts->setDefaultFontManager(SkFontMgr_New_DirectWrite());
#else
        // A null FcConfig makes FontConfig load the system configuration.
        fonts->setDefaultFontManager(SkFontMgr_New_FontConfig(nullptr, SkFontScanner_Make_FreeType()));
#endif
        return fonts;
    }();
    return collection;
}

// Builds an unlaid-out paragraph. Returns nullptr when the input is malformed.
std::unique_ptr<skia::textlayout::Paragraph> adigaBuildParagraph(const char* utf8, int32_t length,
                                                                 const char* family, float size, int32_t weight,
                                                                 int32_t italic, uint8_t r, uint8_t g, uint8_t b,
                                                                 uint8_t a, int32_t max_lines, int32_t align) {
    if (utf8 == nullptr && length > 0) return nullptr;
    if (length < 0 || !(size > 0) || !std::isfinite(size) || weight < 100 || weight > 900) return nullptr;
    using namespace skia::textlayout;
    ParagraphStyle paragraphStyle;
    if (max_lines > 0) {
        // Past the last line the text ends in an ellipsis (U+2026).
        paragraphStyle.setMaxLines(static_cast<size_t>(max_lines));
        paragraphStyle.setEllipsis(SkString("\xE2\x80\xA6"));
    }
    switch (align) {
        case 1: paragraphStyle.setTextAlign(TextAlign::kCenter); break;
        case 2: paragraphStyle.setTextAlign(TextAlign::kEnd); break;
        default: paragraphStyle.setTextAlign(TextAlign::kStart); break;
    }
    TextStyle textStyle;
    textStyle.setFontSize(size);
    if (family != nullptr) textStyle.setFontFamilies({SkString(family)});
    textStyle.setFontStyle(SkFontStyle(weight, SkFontStyle::kNormal_Width,
                                       italic ? SkFontStyle::kItalic_Slant : SkFontStyle::kUpright_Slant));
    textStyle.setColor(SkColorSetARGB(a, r, g, b));
#if SK_MILESTONE >= 160
    // Milestone 160 takes the Unicode services too; the ICU ones are the portable choice.
    auto builder = ParagraphBuilder::make(paragraphStyle, adigaFontCollection(), SkUnicodes::ICU::Make());
#else
    auto builder = ParagraphBuilder::make(paragraphStyle, adigaFontCollection());
#endif
    builder->pushStyle(textStyle);
    builder->addText(utf8 != nullptr ? utf8 : "", static_cast<size_t>(length));
    return builder->Build();
}

// Builds an unlaid-out paragraph from styled spans, one pushStyle per span. Returns nullptr when the input is malformed.
std::unique_ptr<skia::textlayout::Paragraph> adigaBuildSpanParagraph(const adiga_skia_span* spans, int32_t count,
                                                                     int32_t max_lines, int32_t align) {
    if (spans == nullptr || count <= 0) return nullptr;
    using namespace skia::textlayout;
    ParagraphStyle paragraphStyle;
    if (max_lines > 0) {
        paragraphStyle.setMaxLines(static_cast<size_t>(max_lines));
        paragraphStyle.setEllipsis(SkString("\xE2\x80\xA6"));
    }
    switch (align) {
        case 1: paragraphStyle.setTextAlign(TextAlign::kCenter); break;
        case 2: paragraphStyle.setTextAlign(TextAlign::kEnd); break;
        default: paragraphStyle.setTextAlign(TextAlign::kStart); break;
    }
#if SK_MILESTONE >= 160
    auto builder = ParagraphBuilder::make(paragraphStyle, adigaFontCollection(), SkUnicodes::ICU::Make());
#else
    auto builder = ParagraphBuilder::make(paragraphStyle, adigaFontCollection());
#endif
    for (int32_t i = 0; i < count; ++i) {
        const adiga_skia_span& span = spans[i];
        if (span.utf8 == nullptr && span.length > 0) return nullptr;
        if (span.length < 0 || !(span.size > 0) || !std::isfinite(span.size) || span.weight < 100 ||
            span.weight > 900) {
            return nullptr;
        }
        TextStyle textStyle;
        textStyle.setFontSize(span.size);
        if (span.family != nullptr) textStyle.setFontFamilies({SkString(span.family)});
        textStyle.setFontStyle(SkFontStyle(span.weight, SkFontStyle::kNormal_Width,
                                           span.italic ? SkFontStyle::kItalic_Slant : SkFontStyle::kUpright_Slant));
        textStyle.setColor(SkColorSetARGB(span.a, span.r, span.g, span.b));
        builder->pushStyle(textStyle);
        builder->addText(span.utf8 != nullptr ? span.utf8 : "", static_cast<size_t>(span.length));
        builder->pop();
    }
    return builder->Build();
}

}  // namespace

extern "C" {

int adiga_skia_measure_text(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, float width, float* out_width, float* out_height, int32_t* out_lines,
                            int32_t max_lines, int32_t align) {
    if (out_width == nullptr || out_height == nullptr || out_lines == nullptr) return -1;
    if (!(width > 0) || !std::isfinite(width)) return -1;
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, 0, 0, 0, 255, max_lines, align);
    if (!paragraph) return -1;
    paragraph->layout(width);
    *out_width = paragraph->getLongestLine();
    *out_height = paragraph->getHeight();
    *out_lines = static_cast<int32_t>(paragraph->lineNumber());
    return 0;
}

int adiga_skia_draw_text(adiga_skia_canvas* c, const char* utf8, int32_t length, const char* family, float size,
                         int32_t weight, int32_t italic, uint8_t r, uint8_t g, uint8_t b, uint8_t a, float width,
                         int32_t max_lines, int32_t align) {
    if (c == nullptr || c->canvas == nullptr) return -1;
    if (!(width > 0) || !std::isfinite(width)) return -1;
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, r, g, b, a, max_lines, align);
    if (!paragraph) return -1;
    paragraph->layout(width);
    paragraph->paint(c->canvas, 0, 0);
    return 0;
}

int adiga_skia_text_caret_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, int32_t utf16_offset, float* out_x) {
    if (out_x == nullptr || utf16_offset < 0) return -1;
    *out_x = 0;
    if (utf16_offset == 0) return 0;
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, 0, 0, 0, 255, 0, 0);
    if (!paragraph) return -1;
    paragraph->layout(kAdigaUnboundedTextWidth);
    auto boxes = paragraph->getRectsForRange(0, static_cast<unsigned>(utf16_offset),
                                             skia::textlayout::RectHeightStyle::kTight,
                                             skia::textlayout::RectWidthStyle::kTight);
    if (!boxes.empty()) *out_x = boxes.back().rect.fRight;
    return 0;
}

int adiga_skia_text_offset_at_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                int32_t italic, float x, int32_t* out_offset) {
    if (out_offset == nullptr || !std::isfinite(x)) return -1;
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, 0, 0, 0, 255, 0, 0);
    if (!paragraph) return -1;
    paragraph->layout(kAdigaUnboundedTextWidth);
    *out_offset = paragraph->getGlyphPositionAtCoordinate(x, size / 2).position;
    return 0;
}

}  // extern "C"

int adiga_skia_measure_spans(const adiga_skia_span* spans, int32_t count, float width, float* out_width,
                             float* out_height, int32_t* out_lines, int32_t max_lines, int32_t align) {
    if (out_width == nullptr || out_height == nullptr || out_lines == nullptr) return -1;
    if (!(width > 0) || !std::isfinite(width)) return -1;
    auto paragraph = adigaBuildSpanParagraph(spans, count, max_lines, align);
    if (!paragraph) return -1;
    paragraph->layout(width);
    *out_width = paragraph->getLongestLine();
    *out_height = paragraph->getHeight();
    *out_lines = static_cast<int32_t>(paragraph->lineNumber());
    return 0;
}

int adiga_skia_draw_spans(adiga_skia_canvas* c, const adiga_skia_span* spans, int32_t count, float width,
                          int32_t max_lines, int32_t align) {
    if (c == nullptr || !(width > 0) || !std::isfinite(width)) return -1;
    auto paragraph = adigaBuildSpanParagraph(spans, count, max_lines, align);
    if (!paragraph) return -1;
    paragraph->layout(width);
    paragraph->paint(c->canvas, 0, 0);
    return 0;
}

int adiga_skia_text_wrapped_caret(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                  int32_t italic, float width, int32_t utf16_offset, float* out_x, float* out_y) {
    if (out_x == nullptr || out_y == nullptr || utf16_offset < 0) return -1;
    if (!(width > 0) || !std::isfinite(width)) return -1;
    *out_x = 0;
    *out_y = 0;
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, 0, 0, 0, 255, 0, 0);
    if (!paragraph) return -1;
    paragraph->layout(width);
    if (utf16_offset == 0) return 0;
    auto boxes = paragraph->getRectsForRange(0, static_cast<unsigned>(utf16_offset),
                                             skia::textlayout::RectHeightStyle::kTight,
                                             skia::textlayout::RectWidthStyle::kTight);
    if (!boxes.empty()) {
        *out_x = boxes.back().rect.fRight;
        *out_y = boxes.back().rect.fTop;
    }
    return 0;
}

int adiga_skia_text_wrapped_offset(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                   int32_t italic, float width, float x, float y, int32_t* out_offset) {
    if (out_offset == nullptr || !(width > 0) || !std::isfinite(width) || !std::isfinite(x) || !std::isfinite(y)) {
        return -1;
    }
    auto paragraph = adigaBuildParagraph(utf8, length, family, size, weight, italic, 0, 0, 0, 255, 0, 0);
    if (!paragraph) return -1;
    paragraph->layout(width);
    *out_offset = paragraph->getGlyphPositionAtCoordinate(x, y).position;
    return 0;
}

#else  // No text on platforms other than Apple and Windows.

extern "C" {
int adiga_skia_measure_text(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, float width, float* out_width, float* out_height, int32_t* out_lines,
                            int32_t max_lines, int32_t align) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)width;
    (void)out_width; (void)out_height; (void)out_lines; (void)max_lines; (void)align;
    return -1;
}
int adiga_skia_draw_text(adiga_skia_canvas* c, const char* utf8, int32_t length, const char* family, float size,
                         int32_t weight, int32_t italic, uint8_t r, uint8_t g, uint8_t b, uint8_t a, float width,
                         int32_t max_lines, int32_t align) {
    (void)c; (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic;
    (void)r; (void)g; (void)b; (void)a; (void)width; (void)max_lines; (void)align;
    return -1;
}
int adiga_skia_text_caret_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, int32_t utf16_offset, float* out_x) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)utf16_offset; (void)out_x;
    return -1;
}
int adiga_skia_text_offset_at_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                int32_t italic, float x, int32_t* out_offset) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)x; (void)out_offset;
    return -1;
}

}  // extern "C"

#endif  // defined(__APPLE__) || defined(_WIN32)

#else  // !defined(ADIGA_SKIA_ENABLED)

// Stubs: Skia is not linked on other platforms. Canvas creation fails, so no drawing happens.
extern "C" {

adiga_skia_canvas* adiga_skia_canvas_create(uint8_t* rgba, int width, int height) {
    (void)rgba; (void)width; (void)height;
    return nullptr;
}
int adiga_skia_canvas_flush(adiga_skia_canvas* canvas) { (void)canvas; return -1; }
void adiga_skia_canvas_destroy(adiga_skia_canvas* canvas) { (void)canvas; }
int adiga_skia_save(adiga_skia_canvas* canvas) { (void)canvas; return -1; }
int adiga_skia_save_layer(adiga_skia_canvas* canvas, float opacity) { (void)canvas; (void)opacity; return -1; }
int adiga_skia_save_layer_filtered(adiga_skia_canvas* canvas, float opacity, const float* color_matrix,
                                   float blur_sigma_x, float blur_sigma_y) {
    (void)canvas; (void)opacity; (void)color_matrix; (void)blur_sigma_x; (void)blur_sigma_y;
    return -1;
}
int adiga_skia_restore(adiga_skia_canvas* canvas) { (void)canvas; return -1; }
int adiga_skia_translate(adiga_skia_canvas* canvas, float dx, float dy) { (void)canvas; (void)dx; (void)dy; return -1; }
int adiga_skia_concat_affine(adiga_skia_canvas* canvas, float a, float b, float c, float d, float e, float f) {
    (void)canvas; (void)a; (void)b; (void)c; (void)d; (void)e; (void)f;
    return -1;
}
int adiga_skia_clip_rect(adiga_skia_canvas* canvas, float l, float t, float r, float b) {
    (void)canvas; (void)l; (void)t; (void)r; (void)b;
    return -1;
}
int adiga_skia_clip_rrect(adiga_skia_canvas* canvas, float l, float t, float r, float b, const float* radii) {
    (void)canvas; (void)l; (void)t; (void)r; (void)b; (void)radii;
    return -1;
}
int adiga_skia_clip_polygons(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                             int32_t contour_count, int32_t point_count, int32_t even_odd) {
    (void)canvas; (void)points; (void)counts; (void)contour_count; (void)point_count; (void)even_odd;
    return -1;
}
int adiga_skia_draw_color(adiga_skia_canvas* canvas, uint8_t r, uint8_t g, uint8_t b, uint8_t a) {
    (void)canvas; (void)r; (void)g; (void)b; (void)a;
    return -1;
}
int adiga_skia_draw_rect(adiga_skia_canvas* canvas, float l, float t, float r, float b, const adiga_skia_paint* paint) {
    (void)canvas; (void)l; (void)t; (void)r; (void)b; (void)paint;
    return -1;
}
int adiga_skia_draw_rrect(adiga_skia_canvas* canvas, float l, float t, float r, float b, const float* radii,
                          const adiga_skia_paint* paint) {
    (void)canvas; (void)l; (void)t; (void)r; (void)b; (void)radii; (void)paint;
    return -1;
}
int adiga_skia_draw_polygons(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                             const int32_t* closed, int32_t contour_count, int32_t point_count,
                             int32_t even_odd, const adiga_skia_paint* paint) {
    (void)canvas; (void)points; (void)counts; (void)closed; (void)contour_count; (void)point_count;
    (void)even_odd; (void)paint;
    return -1;
}
int adiga_skia_draw_shadow(adiga_skia_canvas* canvas, const float* points, const int32_t* counts,
                           const int32_t* closed, int32_t contour_count, int32_t point_count, int32_t even_odd,
                           uint8_t red, uint8_t green, uint8_t blue, uint8_t alpha,
                           float offset_x, float offset_y, float sigma) {
    (void)canvas; (void)points; (void)counts; (void)closed; (void)contour_count; (void)point_count;
    (void)even_odd; (void)red; (void)green; (void)blue; (void)alpha; (void)offset_x; (void)offset_y; (void)sigma;
    return -1;
}
int adiga_skia_draw_image(adiga_skia_canvas* canvas, const uint8_t* rgba, size_t byte_count,
                          int32_t width, int32_t height, float l, float t, float r, float b) {
    (void)canvas; (void)rgba; (void)byte_count; (void)width; (void)height; (void)l; (void)t; (void)r; (void)b;
    return -1;
}
int adiga_skia_draw_image_tiled(adiga_skia_canvas* canvas, const uint8_t* rgba, size_t byte_count,
                                int32_t width, int32_t height,
                                float tl, float tt, float tr, float tb, float al, float at, float ar, float ab,
                                int32_t repeat_x, int32_t repeat_y, int32_t quality) {
    (void)canvas; (void)rgba; (void)byte_count; (void)width; (void)height; (void)tl; (void)tt; (void)tr; (void)tb;
    (void)al; (void)at; (void)ar; (void)ab; (void)repeat_x; (void)repeat_y; (void)quality;
    return -1;
}

adiga_skia_metal_context* adiga_skia_metal_context_create(const void* device, const void* queue) {
    (void)device; (void)queue;
    return nullptr;
}
void adiga_skia_metal_context_destroy(adiga_skia_metal_context* context) { (void)context; }
adiga_skia_canvas* adiga_skia_metal_canvas_create(adiga_skia_metal_context* context, const void* texture,
                                                  int32_t width, int32_t height) {
    (void)context; (void)texture; (void)width; (void)height;
    return nullptr;
}

}  // extern "C"

extern "C" {
int adiga_skia_measure_text(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, float width, float* out_width, float* out_height, int32_t* out_lines,
                            int32_t max_lines, int32_t align) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)width;
    (void)out_width; (void)out_height; (void)out_lines; (void)max_lines; (void)align;
    return -1;
}
int adiga_skia_draw_text(adiga_skia_canvas* c, const char* utf8, int32_t length, const char* family, float size,
                         int32_t weight, int32_t italic, uint8_t r, uint8_t g, uint8_t b, uint8_t a, float width,
                         int32_t max_lines, int32_t align) {
    (void)c; (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic;
    (void)r; (void)g; (void)b; (void)a; (void)width; (void)max_lines; (void)align;
    return -1;
}
int adiga_skia_measure_spans(const adiga_skia_span* spans, int32_t count, float width, float* out_width,
                             float* out_height, int32_t* out_lines, int32_t max_lines, int32_t align) {
    (void)spans; (void)count; (void)width; (void)out_width; (void)out_height; (void)out_lines; (void)max_lines;
    (void)align;
    return -1;
}
int adiga_skia_draw_spans(adiga_skia_canvas* canvas, const adiga_skia_span* spans, int32_t count, float width,
                          int32_t max_lines, int32_t align) {
    (void)canvas; (void)spans; (void)count; (void)width; (void)max_lines; (void)align;
    return -1;
}
int adiga_skia_text_wrapped_caret(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                  int32_t italic, float width, int32_t utf16_offset, float* out_x, float* out_y) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)width; (void)utf16_offset;
    (void)out_x; (void)out_y;
    return -1;
}
int adiga_skia_text_wrapped_offset(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                   int32_t italic, float width, float x, float y, int32_t* out_offset) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)width; (void)x; (void)y;
    (void)out_offset;
    return -1;
}
int adiga_skia_text_caret_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                            int32_t italic, int32_t utf16_offset, float* out_x) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)utf16_offset; (void)out_x;
    return -1;
}
int adiga_skia_text_offset_at_x(const char* utf8, int32_t length, const char* family, float size, int32_t weight,
                                int32_t italic, float x, int32_t* out_offset) {
    (void)utf8; (void)length; (void)family; (void)size; (void)weight; (void)italic; (void)x; (void)out_offset;
    return -1;
}
}  // extern "C"

#endif  // defined(ADIGA_SKIA_ENABLED)
