#include <metal_stdlib>
using namespace metal;

struct Camera { float4 eye, side, up, forward; };
struct Sample {
    float4 clip [[position]];
    uint object [[flat]];
    uint depthPass [[flat]];
};

vertex Sample drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                        constant Camera &c [[buffer(1)]]) {
    float3 q = as_type<float3>(vertices[id].xyz) - c.eye.xyz;
    float2 xy = float2(dot(q,c.side.xyz),dot(q,c.up.xyz));
    float4 clip = float4(xy*c.side.w/float2(160.f,90.f),c.forward.w,dot(q,c.forward.xyz));
    // Original vertex indices survive compaction. Two crest blocks come
    // first, then one trunk and one crown per tree (36 vertices per block).
    uint object = id < 72u ? 1u+id/36u : 3u+(id-72u)/72u;
    return {clip,object,uint(c.eye.w > 0.f)};
}

fragment float4 recordSurface(Sample s [[stage_in]]) {
    uint word = s.depthPass ? uint(round(s.clip.z*16777215.f)) : s.object;
    return float4(float3(word >> 16,(word >> 8) & 255u,word & 255u)/255.f,1.f);
}
