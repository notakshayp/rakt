#include <metal_stdlib>
using namespace metal;

namespace rakt {
// UVs and derivatives are in local tile coordinates. Evaluate a procedural
// warp before passing its derivatives here. The per-axis folds belong last.
inline float2 atlas_fold(float2 uv, uint mode) {
    return mode == 0u ? saturate(uv) : mode == 1u ? fract(uv)
                                            : 1.f - abs(fract(uv * .5f) * 2.f - 1.f);
}

inline uint atlas_level(float2 extent, float2 dx, float2 dy, uint count) {
    float2 a = extent * dx, b = extent * dy;
    float lod = 0.5f * log2(max(1.f, max(dot(a,a),dot(b,b))));
    return min(count-1u, uint(floor(lod + .5f)));
}

// The origin and extent refer to the resident base level. Bilinear at a
// single mip uses at most one texel of its correctly addressed border.
inline float4 atlas_filter(texture2d<float> sheet, float2 origin, float2 extent,
                           float2 uv, float2 dx, float2 dy, uint mode) {
    constexpr sampler linearMap(coord::normalized,address::clamp_to_edge,
                                filter::linear,mip_filter::nearest);
    float2 mapped = (origin + atlas_fold(uv,mode) * extent) / float(sheet.get_width());
    uint mip = atlas_level(extent,dx,dy,sheet.get_num_mip_levels());
    return sheet.sample(linearMap,mapped,level(float(mip)));
}

inline float3 atlas_normal(float3 encoded, float2 uv, uint mode, float signY) {
    float3 n = encoded * 2.f - 1.f;
    if (mode == 2u) n.xy *= select(float2(1.f),float2(-1.f),fract(uv*.5f)>=.5f);
    n.y *= signY;
    return dot(n,n) < .00005f ? float3(0,0,1) : normalize(n);
}
}
