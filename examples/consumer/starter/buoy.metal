#include <metal_stdlib>
using namespace metal;

vertex float4 drawWorld(uint id [[vertex_id]], device const uint4 *v [[buffer(0)]]) {
    return float4(as_type<float2>(v[id].xy), 0.5f, 1.0f);
}

fragment float4 recordSurface() {
    return float4(0.0f, 1.0f, 1.0f, 1.0f);
}
