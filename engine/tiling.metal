// World-space triangular patches for repeating, statistically uniform scans.
// Supply the unwrapped world coordinates and their screen-space gradients.
// The origin, orientation and scale belong to the patch vertex, so either
// triangle evaluates exactly the same samples along their common edge.
#include <metal_stdlib>
using namespace metal;
namespace rakt {
struct TileChart {
    int2 base;
    int step;
    float3 weight;
};

inline TileChart tile_chart(float2 position) {
    float2 lattice = float2(position.x-position.y*.577350269f,position.y*1.154700538f);
    int2 base = int2(floor(lattice));
    float2 uv = fract(lattice);
    bool upper = uv.x+uv.y > 1.f;
    if (upper) { base += 1; uv = 1.f-uv; }
    float3 w = max(float3(1.f-uv.x-uv.y,uv.x,uv.y),0.f);
    // Narrow blends retain pebble contrast. A vanishing weight has zero slope.
    w *= w;
    w *= w;
    return {base,upper ? -1 : 1,w/(w.x+w.y+w.z)};
}

inline uint cell_seed(int2 cell) {
    uint v = as_type<uint>(cell.x)*0x9e3779b9u + as_type<uint>(cell.y)*0x85ebca6bu + 12347u;
    v ^= v >> 16;
    v *= 0x7feb352du;
    v ^= v >> 15;
    return v;
}

// XY tangent values are signed here and use +V down the material chart.
// Pass the same chart and gradients for the albedo and its tangent map.
inline float3 sample_surface(texture2d_array<float> t, sampler s, uint layer,
                             float2 uv, float2 dx, float2 dy, TileChart chart, bool normal) {
    float3 result = 0.f;
    for (int i=0; i<3; ++i) {
        int2 cell = chart.base+int2(i==1 ? chart.step : 0,i==2 ? chart.step : 0);
        uint seed = cell_seed(cell);
        float2 offset = float2(seed&4095u,(seed>>12)&4095u)*(1.f/4096.f);
        float angle = float(seed>>24)*.0245436926f;
        float2 axis = float2(cos(angle),sin(angle));
        float2x2 rotation = float2x2(axis,float2(-axis.y,axis.x));
        float scale = .82f+.36f*offset.x;
        float2 p = rotation*(uv*scale)+offset;
        float3 c = t.sample(s,p,layer,gradient2d(rotation*(dx*scale),rotation*(dy*scale))).rgb;
        if (normal) {
            float2 slope = transpose(rotation)*((c.xy*2.f-1.f)*float2(1.f,-1.f));
            c = float3(slope,c.z*2.f-1.f);
        }
        result += c*chart.weight[i];
    }
    return normal ? normalize(result+float3(0.f,0.f,1e-6f)) : result;
}
} // namespace rakt
