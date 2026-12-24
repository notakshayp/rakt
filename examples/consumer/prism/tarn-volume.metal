#include <metal_stdlib>
using namespace metal;

struct TarnPixel { float4 clip [[position]]; float3 rgb [[flat]]; };

// Isolated diagnostic pipeline. Each covered pixel is a triangle. Each of
// its three vertices integrates the same sixteen layers from front to back.
vertex TarnPixel drawWorld(uint id [[vertex_id]], device const float4 *rays [[buffer(0)]]) {
    uint k = id / 17u;
    uint j = k * 17u;
    float4 sky = rays[j];
    float3 light = float3(0.f);
    float transmittance = 1.f;
    if (sky.w > 0.f) {
        for (uint i = 1u; i <= 16u; ++i) {
            float4 layer = rays[j+i];
            float t = exp(-layer.w);
            light += layer.rgb * transmittance * (1.f - t);
            transmittance *= t;
        }
    }
    float3 exposed = (light + sky.rgb * transmittance) * abs(sky.w);
    float2 center = float2(k%64u,k/64u) + .5f;
    float2 corner = id%17u==0u ? float2(-.75f,-.75f) :
                    id%17u==1u ? float2(.75f,-.75f) : float2(0.f,.75f);
    float2 uv = (center + corner) / float2(64.f,36.f);
    return {float4(2.f*uv.x-1.f,1.f-2.f*uv.y,.5f,1.f),sqrt(exposed/(1.f+exposed))};
}

fragment float4 recordSurface(TarnPixel in [[stage_in]]) {
    return float4(in.rgb,1.f);
}
