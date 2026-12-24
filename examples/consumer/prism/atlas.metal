#include <metal_stdlib>
using namespace metal;

struct Params { float4 eye, side, up, forward; };
struct Quad {
    float4 clip [[position]];
    float mip [[flat]];
    uint mode [[flat]];
};

vertex Quad drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                      constant Params &c [[buffer(1)]]) {
    return {float4(as_type<float2>(vertices[id].xy),0.5f,1.f),c.eye.w,uint(c.eye.x)};
}

fragment float4 recordSurface(Quad p [[stage_in]], texture2d<float> sheet [[texture(1)]]) {
    constexpr sampler bilinear(coord::normalized,address::clamp_to_edge,filter::linear,mip_filter::nearest);
    float2 uv = fmod(floor(p.clip.xy),45.f)*0.125f-2.25f;
    float2 wrapped = p.mode == 0u ? saturate(uv) : p.mode == 1u ? fract(uv)
                    : 1.f-abs(fract(uv*0.5f)*2.f-1.f);
    float2 origin = float2(p.mode == 1u ? 80.f : 32.f,p.mode == 2u ? 80.f : 32.f);
    float4 c = sheet.sample(bilinear,(origin+wrapped*8.f)/128.f,level(p.mip));
    // Quantize between the reference values to allow hardware rounding.
    // Green is a strict contamination test. Correct samples have zero green.
    return float4(floor(c.r*8.f+0.37f)/8.f,c.g > 0.f ? 1.f : 0.f,floor(c.b*8.f+0.37f)/8.f,1.f);
}
