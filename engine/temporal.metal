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

// A 2x2 tile stores four *separate* samples of the internal pixel. Resolving
// before upsampling would spread a post onto adjacent, fully uncovered wall.
float2 samplePosition(uint k) {
    constexpr float2 offset[] = {float2(.125f,.375f),float2(.625f,.125f),
                                 float2(.875f,.625f),float2(.375f,.875f)};
    return offset[k];
}

fragment RaktPair raktSample(float4 pos [[position]],
                              constant RaktControls &c [[buffer(0)]],
                              constant float4 *scene [[buffer(1)]]) {
    uint2 cell = uint2(pos.xy);
    uint k = (cell.x & 1u) + 2u*(cell.y & 1u);
    float2 at = c.sampleInfo.z == 1.f ? pos.xy :
        float2(cell/2u) + samplePosition(k) + c.sampleInfo.xy;
    RaktHit hit = gameSample(at*c.sizes.zw/c.sizes.xy,scene);
    float id = hit.opacity < 1.f ? -hit.surface : hit.surface;
    return {float4(hit.color,id),float4(hit.motion,hit.depth,hit.previousDepth)};
}

fragment RaktPair raktResolve(float4 pos [[position]], constant RaktControls &c [[buffer(0)]],
                               texture2d<float> light [[texture(0)]],
                               texture2d<float> data [[texture(1)]],
                               texture2d<float> prior [[texture(2)]],
                               texture2d<float> labels [[texture(3)]]) {
    if (c.sampleInfo.z == 1.f) {
        float4 color = light.read(uint2(pos.xy));
        return {float4(color.rgb,1.f),float4(data.read(uint2(pos.xy)).xyz,color.w)};
    }
    float2 scale = c.sizes.zw/c.sizes.xy;
    float2 q = pos.xy/scale;
    float3 now = 0.f;
    float4 surface = 0.f;
    float id = 0.f, taps = 0.f;
    bool reactive = false;
    // There is at most one tap of each orientation in an output pixel.
    // Gather it directly, including the nearest sample as a fallback at
    // very low scales where no subsample lands inside the output footprint.
    float nearest = 1e20f;
    uint2 fallback = uint2(0);
    for (uint k=0; k<4; ++k) {
        float2 delta = samplePosition(k)+c.sampleInfo.xy;
        float2 cell = clamp(floor(q-delta+.5f),float2(0.f),c.sizes.xy-1.f);
        float2 d = (cell+delta)*scale-pos.xy;
        uint2 p = 2u*uint2(cell)+uint2(k&1u,k>>1u);
        if (dot(d,d)<nearest) { nearest=dot(d,d); fallback=p; }
        if (any(d<-.5f) || any(d>=.5f)) continue;
        float4 color = light.read(p);
        float4 info = data.read(p);
        if (taps == 0.f || info.z < surface.z) { surface=info; id=color.w; }
        reactive = reactive || color.w <= 0.f;
        now += color.rgb;
        taps += 1.f;
    }
    if (taps == 0.f) {
        float4 color = light.read(fallback);
        now = color.rgb;
        surface = data.read(fallback);
        id = color.w;
    } else {
        now /= taps;
        if (reactive) id = -abs(id);
    }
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
    // A small motion can safely build confidence. Fast subpixel movement
    // across an edge should use more current light to prevent trailing.
    float speed = smoothstep(.05f,.5f,length(surface.xy));
    float cap = mix(.075f,.025f,speed);
    float3 previousColor = clamp(history.rgb,now-cap,now+cap);
    float frames = min(8.f,history.a+1.f);
    float share = (1.f-1.f/frames)*mix(.85f,.3f,speed);
    return {float4(mix(now,previousColor,share),frames),meta};
}

fragment float4 raktOutput(float4 pos [[position]], texture2d<float> image [[texture(0)]]) {
    float4 pixel = image.read(uint2(pos.xy));
    return float4(pixel.rgb,pixel.a/8.f);
}
