#include <metal_stdlib>
using namespace metal;

// A full-screen triangle. One invocation per output texel, no interpolated
// depth or fixed-function colour blend. The low pass stores premultiplied RGBA.
struct FXPosition { float4 clip [[position]]; };
vertex FXPosition drawWorld(uint id [[vertex_id]]) {
    return {float4(id == 1u ? 3.f : -1.f, id == 2u ? 3.f : -1.f, .5f, 1.f)};
}

struct Hit {
    float depth, opacity;
    uint index;
};

static bool precedes(Hit a, Hit b, device const float4* cards) {
    float2 lhs = cards[4u*a.index+3u].xy;
    float2 rhs = cards[4u*b.index+3u].xy;
    if (lhs.y != rhs.y) return lhs.y < rhs.y;
    if (a.depth != b.depth) return a.depth > b.depth;
    return lhs.x < rhs.x;
}

static float4 layer(device const float4* cards, uint begin, uint end,
                    float2 xy, float depth, bool weighted) {
    Hit list[32];
    uint count = 0u;
    float4 result = float4(0.f);
    float denominator = 0.f;
    for (uint i=begin; i<end; ++i) {
        float4 box = cards[4u*i];
        float4 ink = cards[4u*i+1u];
        float4 info = cards[4u*i+2u];
        float4 flags = cards[4u*i+3u];
        float2 d = xy - box.xy;
        d.x -= d.y * info.z;
        if (any(abs(d) >= box.zw)) continue;
        float z = info.x + d.x * info.w;
        if (z >= depth) continue;
        float alpha = ink.w;
        if (flags.w > .5f) {
            float2 unitPoint = d / box.zw;
            float radial = max(0.f,1.f - dot(unitPoint,unitPoint));
            alpha *= radial * radial;
        }
        if (depth-z < info.y) alpha *= (depth-z)/info.y;
        if (alpha <= 0.f) continue;
        if (weighted) {
            float w = alpha/(1.f+.03f*z*z);
            result.rgb += w*ink.rgb;
            result.a += (1.f-result.a)*alpha;
            denominator += w;
        } else {
            Hit h = {z,alpha,i};
            uint j = count;
            while (j > 0u && precedes(h,list[j-1u],cards)) {
                list[j] = list[j-1u];
                --j;
            }
            list[j] = h;
            ++count;
        }
    }
    if (weighted) {
        if (denominator > 0.f) result.rgb *= result.a/denominator;
        return result;
    }
    for (uint j=0u; j<count; ++j) {
        Hit h = list[j];
        float3 value = cards[4u*h.index+1u].rgb * h.opacity;
        if (cards[4u*h.index+3u].z > .5f) {
            result.rgb += value;
        } else {
            result.rgb = value + result.rgb * (1.f-h.opacity);
            result.a += (1.f-result.a)*h.opacity;
        }
    }
    return result;
}

static uint anchor(uint2 q,uint2 size) {
    uint2 a = min(2u*q+1u,size-1u);
    return a.y*size.x+a.x;
}

fragment float4 recordSurface(FXPosition in [[stage_in]],
                              device const float4* data [[buffer(0)]],
                              device const uint4* marker [[buffer(1)]],
                              texture2d<float, access::read> low [[texture(0)]]) {
    float4 p = in.clip;
    uint4 dims = as_type<uint4>(data[0]);
    uint mode = as_type<uint4>(data[1]).x;
    device const float4* cards = data + 2;
    device const float4* opaque = cards + 4u*dims.w;
    uint2 pos = uint2(p.xy);
    if (marker[0].y == 0u) {
        float depth = opaque[anchor(pos,dims.xy)].w;
        return layer(cards,0u,dims.z,2.f*p.xy,depth,false);
    }
    float4 bg = opaque[pos.y*dims.x+pos.x];
    float4 smoke = float4(0.f);
    bool rerun = mode < 2u;
    if (!rerun) {
        float2 q = p.xy*.5f-.5f;
        int2 origin = int2(floor(q));
        float2 frac = fract(q);
        int2 limit = int2((dims.xy+1u)/2u)-1;
        for (int j=0; j<2 && !rerun; ++j) {
            for (int i=0; i<2; ++i) {
                uint2 at = uint2(clamp(origin+int2(i,j),int2(0),limit));
                if (mode == 2u && opaque[anchor(at,dims.xy)].w != bg.w) {
                    rerun = true;
                    break;
                }
                float w = (i ? frac.x : 1.f-frac.x)*(j ? frac.y : 1.f-frac.y);
                smoke += w*low.read(at);
            }
        }
    }
    if (rerun) smoke = layer(cards,0u,dims.z,p.xy,bg.w,mode==1u);
    float4 thin = layer(cards,dims.z,dims.w,p.xy,bg.w,false);
    return float4(thin.rgb+(1.f-thin.a)*(smoke.rgb+(1.f-smoke.a)*bg.rgb),1.f);
}
