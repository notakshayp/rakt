#include <metal_stdlib>
using namespace metal;

struct Camera { float4 eye, side, up, forward, lens, water; };
struct Vertex { float4 clip [[position]]; uint color [[flat]]; };

vertex Vertex drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                        constant Camera &c [[buffer(1)]]) {
    const uint4 raw = vertices[id];
    const float3 q = as_type<float3>(raw.xyz) - c.eye.xyz;
    const float z = dot(q, c.forward.xyz);
    const float2 xy = float2(dot(q,c.side.xyz),dot(q,c.up.xyz));
    return {float4(xy*c.side.w/float2(c.lens.z,90.f),c.forward.w,z),raw.w};
}

fragment float4 recordSurface(Vertex v [[stage_in]]) {
    const uint c = v.color;
    return float4(float3((c>>16)&255u,(c>>8)&255u,c&255u)/255.f,1.f);
}
