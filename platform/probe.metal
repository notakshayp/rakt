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

// Use scalar loads to keep the host stride at 20 bytes. Metal clips the
// geometry itself and uses the fourth channel for the visible surface group.
struct MeshOut {
    float4 position [[position]];
    uint packedColor [[flat]];
};

vertex MeshOut projectMesh(uint i [[vertex_id]], const device uint *words [[buffer(0)]]) {
    const device uint *p = words + i * 5;
    MeshOut v;
    v.position = as_type<float4>(uint4(p[0], p[1], p[2], p[3]));
    v.packedColor = p[4];
    return v;
}

fragment float4 surfaceColor(MeshOut v [[stage_in]]) {
    const uint a = v.packedColor;
    const uint4 color = uint4(a >> 16, a >> 8, a, a >> 24) & 255u;
    return float4(color) / 255.0;
}
