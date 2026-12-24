// An analytic near field for an elevated moving source, in world metres.
// World XZ is the contact plane. Output XY is horizontal outward flow,
// Z is the amplitude and W the radial distance to the trailing centre.
#include <metal_stdlib>
using namespace metal;
namespace rakt {
inline float4 wash(float3 delta, float2 velocity, float radius, float height, float lifetime) {
    if (radius <= 0.f || height <= 0.f || delta.y > 0.f || delta.y <= -height) return 0.f;
    float2 trail = velocity*max(0.f,lifetime);
    trail *= min(1.f,2.f*radius*rsqrt(max(dot(trail,trail),1e-5f)));
    float along = saturate(-dot(delta.xz,trail)/(dot(trail,trail)+.25f));
    float2 d = delta.xz+along*trail;
    float square = dot(d,d);
    if (square >= radius*radius) return 0.f;
    float distance = sqrt(square);
    float attenuation = (1.f-smoothstep(.12f,1.f,-delta.y/height))*
                        (1.f-smoothstep(.18f,1.f,distance/radius))*
                        (1.f-smoothstep(0.f,1.f,along)*.84f*smoothstep(0.f,1.f,dot(trail,trail)));
    return float4(d*rsqrt(square+.09f)*attenuation,attenuation,distance);
}
} // namespace rakt
