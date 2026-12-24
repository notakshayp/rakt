#include <metal_stdlib>
using namespace metal;

struct Lens { float4 eye, side, up, forward; };
struct MapPoint {
    float4 clip [[position]];
    float height;
    uint sky [[flat]];
};

vertex MapPoint drawWorld(uint i [[vertex_id]], device const uint4 *data [[buffer(0)]],
                          constant Lens &lens [[buffer(1)]]) {
    uint4 entry = data[i];
    float3 p = as_type<float3>(entry.xyz);
    float3 q = p - lens.eye.xyz;
    uint sky = entry.w >> 24;
    float2 st = float2(dot(q,lens.side.xyz),dot(q,lens.up.xyz));
    float4 clip = float4(st*lens.side.w/float2(160,90),lens.forward.w,dot(q,lens.forward.xyz));
    if (sky == 255u) clip = float4(p.xy,0.00001f,1.f);
    return {clip,p.y,sky};
}

fragment float4 recordSurface(MapPoint p [[stage_in]]) {
    if (p.sky == 255u) return float4(.035f,.08f,.14f,1.f);
    float h = saturate(.52f + .17f*p.height);
    float3 color = mix(float3(.04f,.18f,.31f),float3(.15f,.8f,.69f),smoothstep(0.f,.63f,h));
    color = mix(color,float3(1.f,.83f,.26f),smoothstep(.58f,1.f,h));
    float line = abs(fract(4.f*p.height)-.5f);
    float width = max(.015f,2.f*fwidth(p.height));
    return float4(color*(.58f+.42f*smoothstep(0.f,width,line)),1.f);
}
