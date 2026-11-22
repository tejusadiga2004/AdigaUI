#include "adiga_skia.h"

#if defined(ADIGA_SKIA_ENABLED)
#include <cstdint>
#include <limits>
#include <memory>
#include <utility>

#include "include/codec/SkCodec.h"
#include "include/core/SkData.h"
#include "include/core/SkImageInfo.h"

namespace {

/// Builds a codec over the caller's bytes. The data is not copied, so the codec must not outlive the call;
/// every caller here destroys it before returning.
std::unique_ptr<SkCodec> makeCodec(const uint8_t* data, size_t length) {
    sk_sp<SkData> bytes = SkData::MakeWithoutCopy(data, length);
    return SkCodec::MakeFromData(std::move(bytes));
}

/// Reads the codec's dimensions and checks they fit in int32 and are positive.
bool readDimensions(const SkCodec& codec, int32_t* out_width, int32_t* out_height) {
    const SkImageInfo info = codec.getInfo();
    const int64_t width = info.width();
    const int64_t height = info.height();
    if (width <= 0 || height <= 0 || width > std::numeric_limits<int32_t>::max() ||
        height > std::numeric_limits<int32_t>::max()) {
        return false;
    }
    *out_width = static_cast<int32_t>(width);
    *out_height = static_cast<int32_t>(height);
    return true;
}

}  // namespace

int adiga_skia_decode_image_size(const uint8_t* data, size_t length, int32_t* out_width, int32_t* out_height) {
    if (!data || !out_width || !out_height || length == 0) {
        return -1;
    }
    std::unique_ptr<SkCodec> codec = makeCodec(data, length);
    if (!codec) {
        return -1;
    }
    int32_t width = 0;
    int32_t height = 0;
    if (!readDimensions(*codec, &width, &height)) {
        return -1;
    }
    *out_width = width;
    *out_height = height;
    return 0;
}

int adiga_skia_decode_image(const uint8_t* data, size_t length, uint8_t* out_rgba, size_t out_capacity) {
    if (!data || !out_rgba || length == 0) {
        return -1;
    }
    std::unique_ptr<SkCodec> codec = makeCodec(data, length);
    if (!codec) {
        return -1;
    }
    int32_t width = 0;
    int32_t height = 0;
    if (!readDimensions(*codec, &width, &height)) {
        return -1;
    }

    // Row and total sizes, checked against overflow before comparing with the caller's capacity.
    const size_t row_bytes = static_cast<size_t>(width) * 4;
    if (static_cast<size_t>(height) > std::numeric_limits<size_t>::max() / row_bytes) {
        return -1;
    }
    const size_t needed = row_bytes * static_cast<size_t>(height);
    if (out_capacity < needed) {
        return -1;
    }

    const SkImageInfo target =
        SkImageInfo::Make(width, height, kRGBA_8888_SkColorType, kUnpremul_SkAlphaType);
    // Only a complete decode counts. kIncompleteInput (truncated data) and kInvalidInput return -1.
    return codec->getPixels(target, out_rgba, row_bytes) == SkCodec::kSuccess ? 0 : -1;
}

#else  // !defined(ADIGA_SKIA_ENABLED)

int adiga_skia_decode_image_size(const uint8_t* data, size_t length, int32_t* out_width, int32_t* out_height) {
    (void)data;
    (void)length;
    (void)out_width;
    (void)out_height;
    return -1;
}

int adiga_skia_decode_image(const uint8_t* data, size_t length, uint8_t* out_rgba, size_t out_capacity) {
    (void)data;
    (void)length;
    (void)out_rgba;
    (void)out_capacity;
    return -1;
}

#endif  // defined(ADIGA_SKIA_ENABLED)
