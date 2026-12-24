#include <metal_stdlib>
using namespace metal;

struct View { float4 eye, side, up, forward; };

vertex float4 drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                        constant View &view [[buffer(1)]]) {
    float2 p = as_type<float2>(vertices[id].xy) - view.eye.xy;
    return float4(p * 0.5f, 0.5f, 1.0f);
}

fragment float4 recordSurface(texture2d<float> color [[texture(1)]]) {
    constexpr sampler s(coord::normalized, filter::nearest);
    return color.sample(s, float2(0.375f), level(0.0f));
}
