#include <metal_stdlib>
using namespace metal;

struct InstanceRow {
    uint4 box;
    float4 rotation;
    uint4 identity;
};
struct InstanceView {
    uint4 limits;
    uint4 thresholds;
    uint4 forward;
    uint4 planes[7];
};
struct InstanceCamera { float4 eye, side, up, forward, lens, water; };
struct GroveVertex { float4 clip [[position]]; float2 cuts; uint color [[flat]]; uint shade [[flat]]; };

#if defined(RAKT_CULL)
static int instance_distance(int3 center, int4 plane) {
    const int3 t = center * plane.xyz;
    return t.x + t.y + t.z + plane.w;
}

// Three 32-byte indirect argument records followed by three equally sized
// member regions. A bounded reservation keeps instanceCount safe for draws.
kernel void selectInstances(device const InstanceRow *rows [[buffer(0)]],
                            constant InstanceView &view [[buffer(1)]],
                            device atomic_uint *output [[buffer(2)]],
                            uint i [[thread_position_in_grid]]) {
    const uint capacity = view.limits.y;
    if (i >= view.limits.x || i >= capacity) return;
    const InstanceRow row = rows[i];
    const int3 center = int3(row.box.xyz) - 131072;
    const int radius = int(row.box.w);
    for (uint j = 0; j < view.limits.z; ++j) {
        const int4 p = int4(view.planes[j]) - 536870912;
        const int bound = radius * int(abs(p.x) + abs(p.y) + abs(p.z));
        if (instance_distance(center, p) + bound < 0) return;
    }
    const int z = instance_distance(center, int4(view.forward) - 536870912) / 1024;
    const int diameter = 2 * radius * int(view.limits.w);
    const uint tier = (z <= radius + int(view.thresholds.z) || diameter >= z * int(view.thresholds.y))
        ? 2u : (diameter >= z * int(view.thresholds.x) ? 1u : 0u);
    // Reserve once per occupied tier in the active SIMD group. The
    // prefix is local to that tier, even for a partially visible group.
    // Keep every visible lane participating until all tiers are done.
    for (uint k = 0u; k < 3u; ++k) {
        const uint member = tier == k ? 1u : 0u;
        const uint count = simd_sum(member);
        if (count == 0u) continue;
        const uint local = simd_prefix_exclusive_sum(member);
        device atomic_uint *args = output + 8u * k;
        uint base = capacity;
        if (simd_is_first()) {
            uint at = atomic_load_explicit(args + 1, memory_order_relaxed);
            while (at <= capacity && count <= capacity - at) {
                if (atomic_compare_exchange_weak_explicit(args + 1, &at, at + count,
                                                          memory_order_relaxed, memory_order_relaxed)) {
                    base = at;
                    break;
                }
            }
            if (base == capacity) atomic_fetch_add_explicit(args + 5, count, memory_order_relaxed);
        }
        base = simd_broadcast_first(base);
        if (member != 0u && base < capacity) {
            device atomic_uint *dst = output + 24u + 4u * (k * capacity + base + local);
            atomic_store_explicit(dst, i, memory_order_relaxed);
            atomic_store_explicit(dst + 1, row.identity.x, memory_order_relaxed);
            atomic_store_explicit(dst + 2, row.identity.y, memory_order_relaxed);
            atomic_store_explicit(dst + 3, tier, memory_order_relaxed);
        }
    }
}

#endif

vertex GroveVertex drawWorld(uint id [[vertex_id]], uint instance [[instance_id]],
                             device const uint4 *vertices [[buffer(0)]],
                             constant InstanceCamera &c [[buffer(1)]],
                             device const InstanceRow *rows [[buffer(2)]],
                             device const uint4 *selected [[buffer(3)]]) {
    const InstanceRow row = rows[selected[instance].x];
    const float3 p = as_type<float3>(vertices[id].xyz);
    const float3 m = row.rotation.xyz;
    const float3 world = float3(row.box.xyz)/256.f - 512.f +
        float3(m.x*p.x-m.y*p.z, m.z*p.y, m.y*p.x+m.x*p.z);
    const float3 q = world-c.eye.xyz;
    const float z = dot(q,c.forward.xyz);
    const float2 xy = float2(dot(q,c.side.xyz),dot(q,c.up.xyz))+z*c.lens.xy;
    const float4 clip = float4(xy*c.side.w/float2(c.lens.z,90.f),c.forward.w,z);
    const float2 cuts = float2((world.y-c.water.x)*c.water.y,c.lens.w > 0.f ? c.lens.w-z : 1.f);
    return {clip,cuts,row.identity.z,vertices[id].w & 255u};
}

fragment float4 recordSurface(GroveVertex v [[stage_in]]) {
    if (any(v.cuts < 0.f)) discard_fragment();
    const uint c = v.color;
    const float3 rgb = float3((c>>16)&255u,(c>>8)&255u,c&255u);
    return float4(rgb * (float(v.shade)/65025.f),1.f);
}
