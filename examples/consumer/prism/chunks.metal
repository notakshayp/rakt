#include <metal_stdlib>
using namespace metal;

struct Camera { float4 eye, side, up, forward, lens, water; };
struct Vertex {
    float4 clip [[position]];
    float2 distance;
    uint object [[flat]];
    uint depthPass [[flat]];
};

vertex Vertex drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                        constant Camera &c [[buffer(1)]]) {
    const float3 world = as_type<float3>(vertices[id].xyz);
    const float3 q = world - c.eye.xyz;
    const float z = dot(q, c.forward.xyz);
    const float2 xy = float2(dot(q,c.side.xyz), dot(q,c.up.xyz)) + z*c.lens.xy;
    const float4 clip = float4(xy*c.side.w/float2(c.lens.z,90.f), c.forward.w, z);
    const float2 cuts = float2((world.y-c.water.x)*c.water.y, c.lens.w > 0.f ? c.lens.w-z : 1.f);
    return {clip, cuts, vertices[id].w >> 24, uint(c.eye.w > 0.f)};
}

fragment float4 recordSurface(Vertex v [[stage_in]]) {
    if (any(v.distance < 0.f)) discard_fragment();
    const uint word = v.depthPass ? uint(round(v.clip.z*16777215.f)) : v.object;
    return float4(float3(word >> 16, (word >> 8) & 255u, word & 255u)/255.f, 1.f);
}
