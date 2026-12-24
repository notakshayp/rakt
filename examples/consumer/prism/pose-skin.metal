#include <metal_stdlib>
using namespace metal;

// Diagnostic only. One triangle covers one pixel. Each vertex independently
// evaluates LBS using two shared pose transforms and a bind-space position.
struct ComparePoint { float4 clip [[position]]; uint matched [[flat]]; };

static float3 deform(float3 p, device const uint4 *rows, uint slot) {
    float4 q = as_type<float4>(rows[slot]);
    float3 t = as_type<float4>(rows[slot+1]).xyz;
    float3 twice = 2.f * cross(q.xyz,p);
    return t + p + q.w * twice + cross(q.xyz,twice);
}

vertex ComparePoint drawWorld(uint id [[vertex_id]], device const uint4 *rows [[buffer(0)]]) {
    uint pixel = id / 3u;
    uint first = pixel * 3u;
    float4 bindWeight = as_type<float4>(rows[first]);
    uint2 joints = rows[first+1].xy;
    float3 a = deform(bindWeight.xyz,rows,joints.x);
    float3 b = deform(bindWeight.xyz,rows,joints.y);
    float3 p = mix(a,b,bindWeight.w);
    float3 expected = as_type<float4>(rows[first+2]).xyz;
    bool match = all(abs(p-expected) < float3(.0002f));

    float2 center = float2(pixel%84u,pixel/84u) + .5f;
    float2 corner = id%3u==0u ? float2(-.75f,-.75f) :
                    id%3u==1u ? float2(.75f,-.75f) : float2(0.f,.75f);
    float2 uv = (center + corner) / float2(84.f,256.f);
    return {float4(2.f*uv.x-1.f,1.f-2.f*uv.y,.5f,1.f),uint(match)};
}

fragment float4 recordSurface(ComparePoint in [[stage_in]]) {
    return in.matched ? float4(0.f,1.f,0.f,1.f) : float4(1.f,0.f,0.f,1.f);
}
