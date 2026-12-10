#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int32_t id;
    int32_t state;
    float x;  // 0 = left edge, 1 = right edge
    float y;  // 0 = bottom edge, 1 = top edge
} RimTouch;

typedef void (*RimTouchHandler)(uintptr_t device, const RimTouch *touches, int32_t count, double timestamp);

// Starts every multitouch device. Returns the number started, or -1 if MultitouchSupport could not be loaded.
int32_t rim_mt_start(RimTouchHandler handler);

bool rim_brightness_get(float *out);
bool rim_brightness_set(float value);
