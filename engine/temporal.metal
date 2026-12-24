#include <metal_stdlib>
using namespace metal;

// Game contract. Positive surface IDs 1..2048 are exact in half. A nonpositive
// previous depth marks invalid motion. Coordinates and motion use output pixels.
struct RaktHit {
    float3 color;
    float depth;
    float2 motion;
    float previousDepth;
    float surface;
    float opacity;
};
RaktHit gameSample(float2 pixel, constant float4 *scene);

struct RaktControls { float4 sizes; float4 sampleInfo; };
struct RaktPair { float4 light [[color(0)]]; float4 data [[color(1)]]; };

vertex float4 raktScreen(uint id [[vertex_id]]) {
    return float4(id == 1u ? 3.f : -1.f, id == 2u ? 3.f : -1.f, 0.f, 1.f);
}

fragment RaktPair raktSample(float4 pos [[position]],
                              constant RaktControls &c [[buffer(0)]],
                              constant float4 *scene [[buffer(1)]]) {
    constexpr float2 offset[] = {float2(-.375f,-.125f),float2(.125f,-.375f),
                                 float2(.375f,.125f),float2(-.125f,.375f)};
    float2 scale = c.sizes.zw / c.sizes.xy;
    uint count = uint(c.sampleInfo.z);
    RaktHit nearest;
    float3 light = 0.f;
    bool reactive = false;
    for (uint k=0; k<count; ++k) {
        float2 at = pos.xy + c.sampleInfo.xy + (count == 1u ? float2(0.f) : offset[k]);
        RaktHit hit = gameSample(at * scale,scene);
        if (k == 0u || hit.depth < nearest.depth) nearest = hit;
        light += hit.color;
        reactive = reactive || hit.opacity < 1.f;
    }
    float id = reactive ? -nearest.surface : nearest.surface;
    return { float4(light/float(count),id),
             float4(nearest.motion,nearest.depth,nearest.previousDepth) };
}

fragment RaktPair raktResolve(float4 pos [[position]], constant RaktControls &c [[buffer(0)]],
                               texture2d<float> light [[texture(0)]],
                               texture2d<float> data [[texture(1)]],
                               texture2d<float> prior [[texture(2)]],
                               texture2d<float> labels [[texture(3)]]) {
    constexpr sampler linearClamp(coord::pixel,address::clamp_to_edge,filter::linear);
    float2 q = pos.xy*c.sizes.xy/c.sizes.zw;
    float id = light.read(uint2(q)).w;
    float4 surface = data.read(uint2(q));
    float3 now = light.sample(linearClamp,q).rgb;
    float2 previous = pos.xy - surface.xy;
    float4 meta = float4(surface.xyz,id);
    RaktPair fresh = {float4(now,1.f),meta};
    if (c.sampleInfo.w > 0.f || id <= 0.f || surface.w <= 0.f ||
        !all(isfinite(surface)) || any(previous < 0.f) || any(previous >= c.sizes.zw)) return fresh;

    // Reject a changed surface at the reprojected centre. Apply the same
    // identity and depth test to each bilinear tap before renormalizing.
    float4 old = labels.read(uint2(previous));
    float tolerance = .05f*surface.w;
    if (old.w != id || abs(old.z-surface.w) > tolerance) return fresh;
    float2 origin = floor(previous-.5f);
    float2 frac = previous-.5f-origin;
    float4 sum = 0.f;
    float weight = 0.f;
    for (uint i=0; i<4; ++i) {
        float2 d = float2(i&1u,i>>1u);
        float2 p = origin+d;
        if (any(p < 0.f) || any(p >= c.sizes.zw)) continue;
        float4 tag = labels.read(uint2(p));
        if (tag.w != id || abs(tag.z-surface.w) > tolerance) continue;
        float2 w = mix(1.f-frac,frac,d);
        weight += w.x*w.y;
        sum += prior.read(uint2(p))*(w.x*w.y);
    }
    if (weight < .25f) return fresh;
    float4 history = sum / weight;
    // Cap radiance drift on remaining mixed-coverage edges and clamp to the
    // local color envelope. Keep only two generations of output textures.
    float3 lo = now, hi = now;
    for (int y=-1; y<=1; ++y) for (int x=-1; x<=1; ++x) {
        int2 p = clamp(int2(q)+int2(x,y),int2(0),int2(c.sizes.xy)-1);
        float3 v = light.read(uint2(p)).rgb;
        lo = min(lo,v);
        hi = max(hi,v);
    }
    float3 previousColor = clamp(history.rgb,max(lo,now-.15f),min(hi,now+.15f));
    float length = min(8.f,history.a+1.f);
    return {float4(mix(previousColor,now,1.f/length),length),meta};
}

fragment float4 raktOutput(float4 pos [[position]], texture2d<float> image [[texture(0)]]) {
    float4 pixel = image.read(uint2(pos.xy));
    return float4(pixel.rgb,pixel.a/8.f);
}
