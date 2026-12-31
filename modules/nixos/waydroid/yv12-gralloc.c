/* Repair the CrOS gralloc0 buffer metadata for minigbm's single-fd YV12
 * allocation. All allocations and other operations use the original HAL.
 * ABI: Android 13 AArch64, minigbm lineage-18.1 (e5a7769).
 */
#include <stdint.h>
#include <stddef.h>
#include <stdarg.h>

#define YV12 0x32315659u
#define RTLD_NOW 2
#define SEEK_SET 0
#define SEEK_END 2

extern void *dlopen(const char *, int);
extern void *dlsym(void *, const char *);
extern long lseek(int, long, int);

struct hw_module;
struct hw_device;
struct native_handle;
struct android_ycbcr;
typedef const struct native_handle *buffer_handle_t;

struct hw_module_methods {
    int (*open)(const struct hw_module *, const char *, struct hw_device **);
};

/* Android libhardware's LP64 public module ABI. */
struct hw_module {
    uint32_t tag;
    uint16_t module_api_version, hal_api_version;
    const char *id, *name, *author;
    struct hw_module_methods *methods;
    void *dso;
    uint64_t reserved[25];
};

struct gralloc_module {
    struct hw_module common;
    int (*register_buffer)(const struct gralloc_module *, buffer_handle_t);
    int (*unregister_buffer)(const struct gralloc_module *, buffer_handle_t);
    int (*lock)(const struct gralloc_module *, buffer_handle_t, int, int, int, int, int, void **);
    int (*unlock)(const struct gralloc_module *, buffer_handle_t);
    int (*perform)(const struct gralloc_module *, int, ...);
    int (*lock_ycbcr)(const struct gralloc_module *, buffer_handle_t, int, int, int, int, int, struct android_ycbcr *);
    int (*lock_async)(const struct gralloc_module *, buffer_handle_t, int, int, int, int, int, void **, int);
    int (*unlock_async)(const struct gralloc_module *, buffer_handle_t, int *);
    int (*lock_async_ycbcr)(const struct gralloc_module *, buffer_handle_t, int, int, int, int, int, struct android_ycbcr *, int);
    void *get_transport_size, *validate_buffer_size, *reserved_proc[1];
};

struct buffer_info {
    uint32_t drm_fourcc;
    int num_fds;
    int fds[4];
    uint64_t modifier;
    uint32_t offset[4], stride[4];
};

enum { GET_STRIDE, GET_FORMAT, GET_DIMENSIONS, GET_BACKING_STORE, GET_BUFFER_INFO, GET_USAGE };

_Static_assert(sizeof(struct hw_module) == 248, "Unexpected hardware module ABI");
_Static_assert(offsetof(struct gralloc_module, perform) == 280, "Unexpected gralloc ABI");
_Static_assert(sizeof(struct buffer_info) == 64, "Unexpected CrOS buffer info ABI");

static struct gralloc_module *real;
struct gralloc_module HMI;

static int open_module(const struct hw_module *module, const char *name, struct hw_device **device)
{
    return real->common.methods->open(&real->common, name, device);
}
static struct hw_module_methods methods = { .open = open_module };

static int register_buffer(const struct gralloc_module *module, buffer_handle_t handle)
{
    return real->register_buffer(real, handle);
}
static int unregister_buffer(const struct gralloc_module *module, buffer_handle_t handle)
{
    return real->unregister_buffer(real, handle);
}
static int lock_buffer(const struct gralloc_module *module, buffer_handle_t handle, int usage, int l, int t, int w, int h, void **addr)
{
    return real->lock(real, handle, usage, l, t, w, h, addr);
}
static int unlock_buffer(const struct gralloc_module *module, buffer_handle_t handle)
{
    return real->unlock(real, handle);
}
static int lock_ycbcr(const struct gralloc_module *module, buffer_handle_t handle, int usage, int l, int t, int w, int h, struct android_ycbcr *layout)
{
    return real->lock_ycbcr(real, handle, usage, l, t, w, h, layout);
}
static int lock_async(const struct gralloc_module *module, buffer_handle_t handle, int usage, int l, int t, int w, int h, void **addr, int fence)
{
    return real->lock_async(real, handle, usage, l, t, w, h, addr, fence);
}
static int unlock_async(const struct gralloc_module *module, buffer_handle_t handle, int *fence)
{
    return real->unlock_async(real, handle, fence);
}
static int lock_async_ycbcr(const struct gralloc_module *module, buffer_handle_t handle, int usage, int l, int t, int w, int h, struct android_ycbcr *layout, int fence)
{
    return real->lock_async_ycbcr(real, handle, usage, l, t, w, h, layout, fence);
}

/* minigbm stores this linear format in a GR88 allocation but reports a YV12
 * fourcc and just one plane. Describe the actual Y, Cr and Cb planes of the
 * same dma-buf; leave every unsupported or unexpected layout untouched.
 */
static void fix_yv12(buffer_handle_t handle, struct buffer_info *info)
{
    uint32_t width, height;
    int32_t format;
    if (!info || info->drm_fourcc != YV12 || info->num_fds != 1 ||
        info->modifier != 0 || info->offset[0] != 0 || info->fds[0] < 0)
        return;
    if (real->perform(real, GET_FORMAT, handle, &format) || format != YV12 ||
        real->perform(real, GET_DIMENSIONS, handle, &width, &height))
        return;
    uint32_t stride = info->stride[0];
    if (!width || !height || (width & 1) || (height & 1) ||
        stride < width || (stride & 31))
        return;
    uint64_t y_size = (uint64_t)stride * height;
    uint64_t chroma_size = (uint64_t)(stride / 2) * (height / 2);
    uint64_t required = y_size + 2 * chroma_size;
    long size = lseek(info->fds[0], 0, SEEK_END);
    if (size >= 0)
        lseek(info->fds[0], 0, SEEK_SET);
    if (size <= 0 || required > (uint64_t)size || required > UINT32_MAX)
        return;
    info->num_fds = 3;
    info->fds[1] = info->fds[0];
    info->fds[2] = info->fds[0];
    info->offset[1] = (uint32_t)y_size;
    info->offset[2] = (uint32_t)(y_size + chroma_size);
    info->stride[1] = stride / 2;
    info->stride[2] = stride / 2;
}

static int perform(const struct gralloc_module *module, int op, ...)
{
    va_list ap;
    va_start(ap, op);
    int ret;
    if (op == GET_USAGE) {
        uint32_t usage = va_arg(ap, uint32_t);
        uint32_t *out = va_arg(ap, uint32_t *);
        ret = real->perform(real, op, usage, out);
    } else if (op >= GET_STRIDE && op <= GET_BUFFER_INFO) {
        buffer_handle_t handle = va_arg(ap, buffer_handle_t);
        switch (op) {
        case GET_STRIDE:
            ret = real->perform(real, op, handle, va_arg(ap, uint32_t *));
            break;
        case GET_FORMAT:
            ret = real->perform(real, op, handle, va_arg(ap, int32_t *));
            break;
        case GET_DIMENSIONS: {
            uint32_t *width = va_arg(ap, uint32_t *);
            uint32_t *height = va_arg(ap, uint32_t *);
            ret = real->perform(real, op, handle, width, height);
            break;
        }
        case GET_BACKING_STORE:
            ret = real->perform(real, op, handle, va_arg(ap, uint64_t *));
            break;
        case GET_BUFFER_INFO: {
            struct buffer_info *info = va_arg(ap, struct buffer_info *);
            ret = real->perform(real, op, handle, info);
            if (!ret) fix_yv12(handle, info);
            break;
        }
        default:
            ret = -22;
        }
    } else {
        ret = real->perform(real, op);
    }
    va_end(ap);
    return ret;
}

__attribute__((constructor)) static void init(void)
{
    void *library = dlopen("/vendor/lib64/hw/gralloc.minigbm_gbm_mesa.real.so", RTLD_NOW);
    if (!library) return;
    real = dlsym(library, "HMI");
    if (!real) return;
    HMI = *real;
    HMI.common.methods = &methods;
    HMI.register_buffer = register_buffer;
    HMI.unregister_buffer = unregister_buffer;
    HMI.lock = lock_buffer;
    HMI.unlock = unlock_buffer;
    HMI.perform = perform;
    HMI.lock_ycbcr = lock_ycbcr;
    HMI.lock_async = lock_async;
    HMI.unlock_async = unlock_async;
    HMI.lock_async_ycbcr = lock_async_ycbcr;
}
