#include "JobsRemoteKits.h"

extern "C" double jr_map(double offset, double extent) {
    if (!(extent > 0 && __builtin_isfinite(extent) && offset >= 0 && offset <= extent)) {
        return -1;
    }
    return offset / extent;
}

extern "C" int32_t jr_pixel(double ratio, uint32_t size) {
    if (!(ratio >= 0 && ratio <= 1) || size == 0 || size > INT32_MAX) {
        return -1;
    }
    // Clamp the exact far edge to the last valid pixel.
    return ratio == 1 ? static_cast<int32_t>(size - 1) : static_cast<int32_t>(ratio * size);
}
