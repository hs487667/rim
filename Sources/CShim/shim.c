#include "shim.h"
#include <dlfcn.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>

// Layout of MultitouchSupport's per-finger record (private framework, stable since 10.5).
typedef struct { float x, y; } MTPoint;
typedef struct { MTPoint pos, vel; } MTVector;
typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    int32_t state;
    int32_t fingerId;
    int32_t handId;
    MTVector normalized;
    float size;
    int32_t zero1;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;
    int32_t zero2[2];
    float density;
} MTTouch;

typedef void *MTDeviceRef;
typedef int (*MTFrameCallback)(MTDeviceRef, const MTTouch *, int32_t, double, int32_t);

#define RIM_MAX_TOUCHES 20

static RimTouchHandler gHandler;
static CFArrayRef gDevices;

static int frameCallback(MTDeviceRef device, const MTTouch *touches, int32_t count, double timestamp, int32_t frame) {
    (void)frame;
    RimTouch out[RIM_MAX_TOUCHES];
    int32_t n = count < RIM_MAX_TOUCHES ? count : RIM_MAX_TOUCHES;
    for (int32_t i = 0; i < n; i++) {
        out[i].id = touches[i].identifier;
        out[i].state = touches[i].state;
        out[i].x = touches[i].normalized.pos.x;
        out[i].y = touches[i].normalized.pos.y;
    }
    if (gHandler) gHandler((uintptr_t)device, out, n, timestamp);
    return 0;
}

int32_t rim_mt_start(RimTouchHandler handler) {
    void *h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_LAZY);
    if (!h) return -1;
    CFArrayRef (*createList)(void) = dlsym(h, "MTDeviceCreateList");
    void (*registerCallback)(MTDeviceRef, MTFrameCallback) = dlsym(h, "MTRegisterContactFrameCallback");
    int32_t (*start)(MTDeviceRef, int32_t) = dlsym(h, "MTDeviceStart");
    if (!createList || !registerCallback || !start) return -1;

    gHandler = handler;
    gDevices = createList();  // kept for the process lifetime
    if (!gDevices) return 0;
    CFIndex n = CFArrayGetCount(gDevices);
    for (CFIndex i = 0; i < n; i++) {
        MTDeviceRef dev = (MTDeviceRef)CFArrayGetValueAtIndex(gDevices, i);
        registerCallback(dev, frameCallback);
        start(dev, 0);
    }
    return (int32_t)n;
}

static int (*pGetBrightness)(CGDirectDisplayID, float *);
static int (*pSetBrightness)(CGDirectDisplayID, float);

static void loadDisplayServices(void) {
    static bool tried = false;
    if (tried) return;
    tried = true;
    void *h = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY);
    if (!h) return;
    pGetBrightness = dlsym(h, "DisplayServicesGetBrightness");
    pSetBrightness = dlsym(h, "DisplayServicesSetBrightness");
}

static CGDirectDisplayID builtinDisplay(void) {
    CGDirectDisplayID ids[16];
    uint32_t n = 0;
    if (CGGetOnlineDisplayList(16, ids, &n) != kCGErrorSuccess) return 0;
    for (uint32_t i = 0; i < n; i++) {
        if (CGDisplayIsBuiltin(ids[i])) return ids[i];
    }
    return 0;
}

bool rim_brightness_get(float *out) {
    loadDisplayServices();
    CGDirectDisplayID d = builtinDisplay();
    return d && pGetBrightness && pGetBrightness(d, out) == 0;
}

bool rim_brightness_set(float value) {
    loadDisplayServices();
    CGDirectDisplayID d = builtinDisplay();
    return d && pSetBrightness && pSetBrightness(d, value) == 0;
}
