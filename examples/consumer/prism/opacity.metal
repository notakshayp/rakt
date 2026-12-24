#include <metal_stdlib>
using namespace metal;

// The game packs a material index, cutoff and two UV endpoints into the
// optional surface word. Four corners share a constant material.
struct Lens { float4 eye, side, up, forward; };
struct Probe {
    float4 clip [[position]];
    float2 uv;
    uint material [[flat]];
    float cutoff [[flat]];
    float mip [[flat]];
};

vertex Probe drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                       constant Lens &lens [[buffer(1)]]) {
    uint4 src = vertices[id];
    float3 q = as_type<float3>(src.xyz) - lens.eye.xyz;
    uint mat = src.w >> 24;
    float2 uv = float2((src.w >> 8) & 255u, src.w & 255u) / 255.f;
    uv = (uv + float2(mat == 2u ? 1.f : 0.f, 0.f)) * .5f;
    float2 xy = float2(dot(lens.side.xyz,q), dot(lens.up.xyz,q));
    if (lens.eye.w < 0.f) {
        // Perspective dolly. Scale the reference focal length to 320 x 180.
        float4 clip = float4(xy*lens.side.w/float2(160.f,90.f),
                             lens.forward.w,dot(lens.forward.xyz,q));
        return {clip,uv,mat,float((src.w>>16)&255u),-1.f};
    }
    // Orthographic mirror camera. Its vertical basis changes handedness.
    if (lens.eye.y < 0.f) xy.y = -xy.y;
    float depth = 1.f - dot(lens.forward.xyz,q) / 8.f;
    return {float4(xy, depth, 1.f), uv, mat, float((src.w >> 16) & 255u), lens.eye.w};
}

fragment float4 recordSurface(Probe p [[stage_in]], texture2d<float> atlas [[texture(0)]]) {
    constexpr sampler nearestMask(coord::normalized, address::clamp_to_edge,
                                  filter::nearest, mip_filter::nearest);
    if (p.material != 4u) {
        float a = p.mip < 0.f ? atlas.sample(nearestMask,p.uv).r
                              : atlas.sample(nearestMask,p.uv,level(p.mip)).r;
        if (round(255.f*a) < p.cutoff) discard_fragment();
    }
    // Encode material in red/blue and the winning fragment's depth in green.
    float2 tag = p.material == 1u ? float2(240,50) :
                 p.material == 2u ? float2(35,170) : float2(27,225);
    return float4(tag.x,round(p.clip.z*128.f),tag.y,255.f)/255.f;
}
