#include <metal_stdlib>
using namespace metal;

// The center of the render target is inside, its four corners are outside.
vertex float4 crest(uint i [[vertex_id]]) {
    constexpr float2 points[] = { float2(-0.8, -0.7), float2(0.8, -0.7), float2(0.0, 0.8) };
    return float4(points[i], 0.0, 1.0);
}

fragment float4 vermilion() {
    return float4(1.0, 0.0, 0.0, 1.0);
}
