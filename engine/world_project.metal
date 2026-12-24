#include <metal_stdlib>
using namespace metal;

struct WorldRaster {
    float4 position [[position]];
    uint word [[flat]];
    uint lines [[flat]];
};

// Shared SDK camera record. The background uses the original triangle's
// clip coordinates and a reverse-Z depth behind the entire region.
vertex WorldRaster drawWorld(uint id [[vertex_id]],
                             device const uint4 *points [[buffer(0)]],
                             constant float4 *camera [[buffer(1)]]) {
    WorldRaster out;
    uint4 item = points[id];
    float3 p = as_type<float4>(item).xyz;
    out.word = item.w;
    out.lines = max(1u,uint(camera[0].w));
    if ((item.w >> 24u) == 0u) {
        out.position = float4(p.xy,0.0000001f,1.0f);
    } else {
        float3 q = p-camera[0].xyz;
        float lens = camera[1].w;
        out.position = float4(dot(q,camera[1].xyz)*lens/160.0f,
                              dot(q,camera[2].xyz)*lens/90.0f,
                              max(0.001f,camera[3].w),dot(q,camera[3].xyz));
    }
    return out;
}

fragment float4 recordSurface(WorldRaster in [[stage_in]]) {
    uint id = in.word >> 24u;
    uint3 rgb = uint3((in.word >> 16u)&255u,(in.word >> 8u)&255u,in.word&255u);
    if (id == 0u) {
        uint fog = min(200u,(uint(in.position.y)+1u)*200u/in.lines);
        rgb = (rgb*(256u-fog)+uint3(248u,218u,184u)*fog)/256u;
    }
    return float4(float3(rgb),float(id))/255.0f;
}
