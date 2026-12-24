#include <metal_stdlib>
using namespace metal;

struct Camera { float4 eye, side, up, forward; };
struct Sample {
    float4 clip [[position]];
    uint material [[flat]];
};

vertex Sample drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                        constant Camera &c [[buffer(1)]]) {
    uint4 src = vertices[id];
    float3 p = as_type<float3>(src.xyz);
    float3 q = p-c.eye.xyz;
    float2 screen = float2(dot(q,c.side.xyz),dot(q,c.up.xyz))*c.side.w/float2(160.f,90.f);
    float4 clip = float4(screen,c.forward.w,dot(q,c.forward.xyz));
    if ((src.w>>24)==255u) clip = float4(p.xy,0.00001f,1.f);
    return {clip,src.w};
}

// An inspection pass over the same indexed stream.
fragment float4 recordSurface(Sample p [[stage_in]]) {
    uint word = p.material;
    return float4(float3((word>>16)&255u,(word>>8)&255u,word&255u)/255.f,1.f);
}
