#include <metal_stdlib>
using namespace metal;

static bool obstructed(device const float4 *tri, uint triangles, float3 p, float3 wi, float limit) {
    for (uint j=0;j<triangles;++j) {
        float3 a=tri[3*j].xyz;
        float3 b=tri[3*j+1].xyz-a, c=tri[3*j+2].xyz-a;
        float3 h=cross(wi,c);
        float det=dot(b,h);
        if (abs(det)<1e-8f) continue;
        float3 q=p-a;
        float u=dot(q,h)/det;
        if (u<0.f || u>1.f) continue;
        float3 v0=cross(q,b);
        float v=dot(wi,v0)/det;
        if (v<0.f || u+v>1.f) continue;
        float t=dot(c,v0)/det;
        if (t>1e-5f && t<limit-1e-5f) return true;
    }
    return false;
}

kernel void tracePanel(device const float4 *args [[buffer(0)]],
                       device float4 *out [[buffer(1)]],
                       uint id [[thread_position_in_grid]]) {
    const uint count=uint(args[0].w);
    if (id>=count) return;
    const uint triangles=uint(args[1].w), samples=uint(args[2].w);
    const uint side=uint(sqrt(float(samples))+0.5f);
    const float3 u=args[1].xyz, v=args[2].xyz, normal=normalize(cross(u,v));
    const float3 power=args[3].xyz;
    device const float4 *site=args+4+id*3;
    device const float4 *tri=args+4+count*3;
    float3 diffuse=0.f, specular=0.f;
    for (uint j=0;j<samples;++j) {
        uint k=(j*149u+37u)%samples;
        float2 uv=2.f*(float2(k%side,k/side)+0.5f)/float(side)-1.f;
        float3 delta=args[0].xyz+u*uv.x+v*uv.y-site[0].xyz;
        float d2=dot(delta,delta);
        if (d2<1e-14f) continue;
        float3 wi=delta*rsqrt(d2);
        float cosine=dot(wi,site[1].xyz);
        if (cosine<=0.f || obstructed(tri,triangles,site[0].xyz,wi,sqrt(d2))) continue;
        float gain=cosine*abs(dot(normal,wi))*args[3].w/(3.14159265f*max(d2,1e-4f));
        float3 h=wi+site[2].xyz;
        h=dot(h,h)<1e-14f ? site[1].xyz : normalize(h);
        float n=saturate(dot(h,site[1].xyz)), gloss=site[0].w;
        float n4=n*n*n*n, n8=n4*n4;
        float highlight=mix(n4,n8*n8*n8*n8,gloss);
        diffuse+=power*gain;
        specular+=power*gain*highlight*(0.04f+gloss);
    }
    out[id*2]=float4(diffuse/float(samples),1.f);
    out[id*2+1]=float4(specular/float(samples),1.f);
}
