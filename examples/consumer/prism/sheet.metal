#include <metal_stdlib>
using namespace metal;

struct Lens { float4 eye, side, up, forward, lens, water, tile; };
struct Out {
    float4 clip [[position]];
    float4 edges;
    float2 cuts;
    uint object [[flat]];
    float style [[flat]];
};
vertex Out drawWorld(uint index [[vertex_id]], device const uint4 *vertices [[buffer(0)]], constant Lens &c [[buffer(1)]]) {
    const float3 v = as_type<float3>(vertices[index].xyz);
    const float3 d = v-c.eye.xyz;
    const float z = dot(d,c.forward.xyz);
    const float2 p = (float2(dot(d,c.side.xyz),dot(d,c.up.xyz))+z*c.lens.xy)*c.side.w/float2(c.lens.z,90.f);
    return {float4(p*c.tile.xy+z*c.tile.zw,c.forward.w,z),
            float4(z+p,z-p),float2((v.y-c.water.x)*c.water.y,c.lens.w>0.f ? c.lens.w-z : 1.f),
            vertices[index].w>>24,c.eye.w};
}
fragment float4 recordSurface(Out f [[stage_in]]) {
    if (any(f.edges<0.f) || any(f.cuts<0.f)) discard_fragment();
    if (f.style<0.f) {
        const float3 colors[6] = {float3(0),float3(0.18,0.75,0.89),float3(1,0.46,0.04),
            float3(0.50,0.75,0.1),float3(0.98,0.11,0.39),float3(0.43,0.31,0.91)};
        return float4(colors[min(f.object,5u)],1.f);
    }
    const uint word = f.style>0.f ? uint(round(f.clip.z*16777215.f)) : f.object;
    return float4(float3(word>>16,(word>>8)&255u,word&255u)/255.f,1.f);
}
