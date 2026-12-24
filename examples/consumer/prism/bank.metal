#include <metal_stdlib>
using namespace metal;

struct Lens { float4 eye, side, up, forward; };
struct Bank {
    float4 clip [[position]];
    float2 uv;
    uint object [[flat]];
    uint mode [[flat]];
};

vertex Bank drawWorld(uint id [[vertex_id]],device const uint4 *vertices [[buffer(0)]],
                      constant Lens &lens [[buffer(1)]]) {
    float3 p = as_type<float3>(vertices[id].xyz);
    float3 q = p-lens.eye.xyz;
    uint code = uint(lens.eye.w);
    float2 xy = float2(dot(lens.side.xyz,q),dot(lens.up.xyz,q));
    // The mirror is an unrotated horizontal plane. All vertices are above it.
    if (code / 4 == 1u) xy.y = -xy.y;
    float4 clip = float4(xy*lens.side.w/float2(160.f,90.f),lens.forward.w,dot(lens.forward.xyz,q));
    uint object = id < 6u ? 1u : 3u+(id-6u)/72u;
    return {clip,float2((p.x+10.f)*.05f,p.y*.125f),object,code%4};
}

fragment float4 recordSurface(Bank p [[stage_in]], texture2d<float> mask [[texture(0)]]) {
    constexpr sampler pointFilter(coord::normalized,address::clamp_to_edge,filter::nearest);
    if (p.object == 1u && mask.sample(pointFilter,p.uv,level(0.f)).r < 0.5f) discard_fragment();
    if (p.mode == 2u) {
        uint color = p.object == 1u ? 0xa47142u : (p.object%2 ? 0x329972u : 0x6fd0a0u);
        return float4(float3(color>>16,(color>>8)&255u,color&255u)/255.f,1.f);
    }
    uint word = p.mode == 1u ? uint(round(p.clip.z*16777215.f)) : p.object;
    return float4(float3(word>>16,(word>>8)&255u,word&255u)/255.f,1.f);
}
