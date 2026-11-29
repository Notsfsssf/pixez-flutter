#include <memory>

#include "GCTGifEncoder.h"

#ifdef _WIN32
#define PIXEZ_GIF_EXPORT extern "C" __declspec(dllexport)
#else
#define PIXEZ_GIF_EXPORT extern "C" __attribute__((visibility("default")))
#endif

PIXEZ_GIF_EXPORT GCTGifEncoder* pixez_gif_open(const char* path, uint16_t width,
                                              uint16_t height) noexcept {
    try {
        auto encoder = std::make_unique<GCTGifEncoder>();
        if (encoder->init(width, height, path)) {
            return encoder.release();
        }
    } catch (...) {
    }
    return nullptr;
}

PIXEZ_GIF_EXPORT int32_t pixez_gif_add_frame(GCTGifEncoder* encoder,
                                             const uint32_t* pixels,
                                             int32_t delay_ms) noexcept {
    try {
        encoder->encodeFrame(pixels, delay_ms);
        return 1;
    } catch (...) {
        return 0;
    }
}

PIXEZ_GIF_EXPORT int32_t pixez_gif_finish(GCTGifEncoder* encoder) noexcept {
    try {
        return encoder->finish();
    } catch (...) {
        return 0;
    }
}

PIXEZ_GIF_EXPORT void pixez_gif_destroy(GCTGifEncoder* encoder) noexcept {
    delete encoder;
}
