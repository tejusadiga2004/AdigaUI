#include "adiga_skia.h"

#if defined(__APPLE__)
#include "include/core/SkCanvas.h"
#include "include/core/SkColor.h"
#include "include/core/SkImageInfo.h"
#include "include/core/SkPaint.h"
#include "include/core/SkPixmap.h"
#include "include/core/SkRect.h"
#include "include/core/SkSurface.h"
#endif

extern "C" int adiga_skia_probe_green(int width, int height, float x, float y, float w, float h, int px, int py) {
#if defined(__APPLE__)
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
    // Skia is only linked on Apple platforms in this milestone (see Package.swift).
    (void)width; (void)height; (void)x; (void)y; (void)w; (void)h; (void)px; (void)py;
    return -1;
#endif
}
