#include "adiga_skia.h"

#if defined(ADIGA_SKIA_ENABLED)
#include <cmath>
#include <vector>

#include "include/core/SkBlurTypes.h"
#include "include/core/SkCanvas.h"
#include "include/core/SkColor.h"
#include "include/core/SkData.h"
#include "include/core/SkImage.h"
#include "include/core/SkImageInfo.h"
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
    SkPixmap destination(SkImageInfo::Make(c->width, c->height, kRGBA_8888_SkColorType,
                                           c->opaque ? kPremul_SkAlphaType : kUnpremul_SkAlphaType),
                         c->pixels, static_cast<size_t>(c->width) * 4);
    return c->surface->readPixels(destination, 0, 0) ? 0 : -1;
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
    c->canvas->clipRect(SkRect::MakeLTRB(left, top, right, bottom), false);
    return 0;
}

int adiga_skia_clip_rrect(adiga_skia_canvas* c, float left, float top, float right, float bottom,
                          const float* radii) {
    if (c == nullptr || radii == nullptr) return -1;
    c->canvas->clipRRect(makeRRect(left, top, right, bottom, radii), false);
    return 0;
}

int adiga_skia_clip_polygons(adiga_skia_canvas* c, const float* points, const int32_t* counts,
                             int32_t contour_count, int32_t point_count, int32_t even_odd) {
    if (c == nullptr || (contour_count > 0 && (points == nullptr || counts == nullptr))) return -1;
    if (contour_count > 0 && !countsFit(counts, contour_count, point_count)) return -1;
    c->canvas->clipPath(makePath(points, counts, nullptr, contour_count, even_odd != 0), false);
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

}  // extern "C"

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

#endif  // defined(ADIGA_SKIA_ENABLED)
