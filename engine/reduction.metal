#include <metal_stdlib>
using namespace metal;

// Buffer 1 carries two camera records and the output size, set by
// rakt.mac.draw_reduction. Use the coverage test for every pass.
struct LodCamera { float4 eye, side, up, forward; };
struct LodUniforms { LodCamera now, prior; float4 extent; };
struct LodFragment {
    float4 clip [[position]];
    float4 priorClip;
    float3 world;
    float2 extent [[flat]];
    uint samples [[flat]];
    uint coarse [[flat]];
    uint word [[flat]];
    uint mode [[flat]];
    uint history [[flat]];
    float previousNear [[flat]];
};

inline float4 lodProject(float3 p, constant LodCamera &cam, float2 size) {
    float3 q = p - cam.eye.xyz;
    float2 xy = float2(dot(q,cam.side.xyz), dot(q,cam.up.xyz));
    float2 scale = float2(size.y/size.x,1.f)*cam.side.w/90.f;
    return float4(xy*scale, max(cam.forward.w,0.001f), dot(q,cam.forward.xyz));
}

vertex LodFragment drawWorld(uint id [[vertex_id]],
                             device const uint4 *vertices [[buffer(0)]],
                             constant LodUniforms &v [[buffer(1)]]) {
    float3 p = as_type<float3>(vertices[id].xyz);
    return {lodProject(p,v.now,v.extent.xy), lodProject(p,v.prior,v.extent.xy),
            p, v.extent.xy, uint(v.now.eye.w), uint(v.now.up.w),
            vertices[id].w, uint(v.prior.up.w), uint(v.prior.eye.w), max(v.prior.forward.w,0.001f)};
}

inline bool lodKeep(LodFragment f) {
    uint2 p = uint2(f.clip.xy);
    uint rank = 0;
    for (uint i = 0; i < 3; ++i) {
        rank = (rank<<2) | ((((p.x^p.y)>>i)&1u)<<1) | ((p.y>>i)&1u);
    }
    return (rank < f.samples) == bool(f.coarse);
}

// Previous clip coordinates are perspective-correctly interpolated on the
// current geometry. Triangle indices do not need to survive a detail change.
inline float2 lodVelocity(LodFragment f) {
    float2 prior = (f.priorClip.xy/f.priorClip.w*float2(0.5f,-0.5f)+0.5f)*f.extent;
    return f.clip.xy-prior;
}

fragment float4 recordSurface(LodFragment f [[stage_in]]) {
    float3 normal = normalize(cross(dfdx(f.world),dfdy(f.world)));
    if (!lodKeep(f)) discard_fragment();
    float id = float(f.word>>24);
    if (f.mode == 1) {
        float2 motion = float2(0.f);
        if (f.history && f.priorClip.w >= f.previousNear) {
            motion = clamp(round(lodVelocity(f)*8.f)+128.f,1.f,255.f);
        }
        return float4(float3(id,motion)/255.f,1.f);
    }
    if (f.mode == 2) {
        uint mm = uint(clamp(round(1000.f/f.clip.w),1.f,65535.f));
        return float4(float3(id,mm>>8,mm&255u)/255.f,1.f);
    }
    float3 base = float3((f.word>>16)&255u,(f.word>>8)&255u,f.word&255u)/255.f;
    float light = 0.4f+0.6f*abs(dot(normal,normalize(float3(-0.4f,0.7f,-0.62f))));
    return float4(base*light,1.f);
}
