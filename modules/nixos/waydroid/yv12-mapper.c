/* The Mesa minigbm backend allocates Android YV12 as a single linear GR88
 * buffer. Mapper 4.0 still describes three logical Y, Cr and Cb planes, but
 * reads their offsets and strides from the one-plane allocation metadata.
 * These replacements are used only by the mapper's metadata queries.
 */
#include <stdint.h>
#include <stdbool.h>

#define YVU420_ANDROID 0x37393939u

struct cros_buffer;
#define GETTER(result, name, symbol, ...) \
    extern result name(const struct cros_buffer *, ##__VA_ARGS__) __asm__(symbol)

GETTER(uint32_t, width, "_ZNK19cros_gralloc_buffer9get_widthEv");
GETTER(uint32_t, height, "_ZNK19cros_gralloc_buffer10get_heightEv");
GETTER(uint32_t, format, "_ZNK19cros_gralloc_buffer10get_formatEv");
GETTER(uint64_t, modifier, "_ZNK19cros_gralloc_buffer19get_format_modifierEv");
GETTER(uint64_t, total_size, "_ZNK19cros_gralloc_buffer14get_total_sizeEv");
GETTER(uint32_t, num_planes, "_ZNK19cros_gralloc_buffer14get_num_planesEv");
GETTER(uint32_t, plane_offset, "_ZNK19cros_gralloc_buffer16get_plane_offsetEj", uint32_t);
GETTER(uint32_t, plane_stride, "_ZNK19cros_gralloc_buffer16get_plane_strideEj", uint32_t);
GETTER(uint32_t, plane_size, "_ZNK19cros_gralloc_buffer14get_plane_sizeEj", uint32_t);

struct yv12_layout {
    uint32_t stride, y_size, chroma_size;
};

static bool get_layout(const struct cros_buffer *buffer, uint32_t plane,
                       struct yv12_layout *layout)
{
    if (plane >= 3 || format(buffer) != YVU420_ANDROID ||
        num_planes(buffer) != 1 || modifier(buffer) != 0 ||
        plane_offset(buffer, 0) != 0)
        return false;

    uint32_t w = width(buffer), h = height(buffer);
    uint32_t stride = plane_stride(buffer, 0);
    if (!w || !h || (w & 1) || (h & 1) || stride < w || (stride & 31))
        return false;

    uint64_t y_size = (uint64_t)stride * h;
    uint64_t chroma_size = (uint64_t)(stride / 2) * (h / 2);
    uint64_t required = y_size + 2 * chroma_size;
    if (required > total_size(buffer) || required > UINT32_MAX)
        return false;

    *layout = (struct yv12_layout){stride, (uint32_t)y_size, (uint32_t)chroma_size};
    return true;
}

uint32_t fixed_plane_offset(const struct cros_buffer *buffer, uint32_t plane)
    __asm__("_ZNK19cros_gralloc_buffer16fix_plane_offsetEj");
uint32_t fixed_plane_offset(const struct cros_buffer *buffer, uint32_t plane)
{
    struct yv12_layout layout;
    if (!get_layout(buffer, plane, &layout) || plane == 0)
        return plane_offset(buffer, plane);
    return layout.y_size + (plane - 1) * layout.chroma_size;
}

uint32_t fixed_plane_stride(const struct cros_buffer *buffer, uint32_t plane)
    __asm__("_ZNK19cros_gralloc_buffer16fix_plane_strideEj");
uint32_t fixed_plane_stride(const struct cros_buffer *buffer, uint32_t plane)
{
    struct yv12_layout layout;
    if (!get_layout(buffer, plane, &layout) || plane == 0)
        return plane_stride(buffer, plane);
    return layout.stride / 2;
}

uint32_t fixed_plane_size(const struct cros_buffer *buffer, uint32_t plane)
    __asm__("_ZNK19cros_gralloc_buffer14fix_plane_sizeEj");
uint32_t fixed_plane_size(const struct cros_buffer *buffer, uint32_t plane)
{
    struct yv12_layout layout;
    if (!get_layout(buffer, plane, &layout))
        return plane_size(buffer, plane);
    return plane == 0 ? layout.y_size : layout.chroma_size;
}
