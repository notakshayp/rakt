#include <metal_stdlib>
using namespace metal;

struct Camera { float4 eye, side, up, forward; };
struct Face {
    float4 clip [[position]];
    float3 point;
    float4 eye [[flat]];
    uint word [[flat]];
};

vertex Face drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                      constant Camera &c [[buffer(1)]]) {
    uint4 entry = vertices[id];
    float3 p = as_type<float3>(entry.xyz);
    float3 q = p - c.eye.xyz;
    float4 clip = float4(dot(q,c.side.xyz)*c.side.w/160.f, dot(q,c.up.xyz)*c.side.w/90.f,
                         c.forward.w, dot(q,c.forward.xyz));
    if ((entry.w >> 24) == 255u) clip = float4(p.xy, 0.00001f, 1.f);
    return {clip, p, c.eye, entry.w};
}

float hash21(float2 p) {
    float3 a = fract(p.xyx * float3(.1031f,.1137f,.0973f));
    a += dot(a,a.yzx+33.33f);
    return fract((a.x+a.y)*a.z);
}

// Distant ridges, the crescent moon and pinprick stars behind the island.
float3 twilight(float2 p, float t) {
    float3 color = mix(float3(.46f,.26f,.55f),float3(.035f,.046f,.19f),smoothstep(-.1f,1.f,p.y));
    color += float3(.9f,.35f,.11f)*exp(-4.f*abs(p.y+.04f));
    float2 moon = p-float2(1.03f,.48f);
    color += float3(.17f,.48f,.6f)*exp(-4.f*length(moon));
    color += float3(.9f,1.f,1.f)*(1.f-smoothstep(.14f,.144f,length(moon)))
             * smoothstep(.125f,.13f,length(moon-float2(-.052f,.032f)));
    float2 st = p*28.f;
    float s = hash21(floor(st));
    float k = length(fract(st)-.5f);
    color += smoothstep(.91f,1.f,s)*exp(-k*19.f)*(.86f+.14f*cos(t+70.f*s));
    for (int i=0; i<3; ++i) {
        float u = p.x*6.f+float(i)*11.f;
        float ridge = -.12f-float(i)*.22f+.09f*sin(u)+.04f*sin(4.f*u)+.027f*sin(9.f*u);
        if (p.y < ridge) color = mix(float3(.31f,.25f,.55f),float3(.024f,.041f,.14f),
                                     saturate(.24f*float(i)-.57f*p.y));
    }
    return color;
}

fragment float4 recordSurface(Face in [[stage_in]]) {
    float3 p = in.point;
    uint kind = in.word >> 24;
    // The offline exporter requests a separate ID, depth and matte pass.
    // Fragment position.w is reciprocal clip w (forward depth in metres).
    if (in.eye.w == -1.f) {
        if (kind == 255u) return float4(0.f);
        uint cm = uint(clamp(round(100.f / in.clip.w), 1.f, 65535.f));
        return float4(float(kind), float(cm >> 8), float(cm & 255u), 255.f) / 255.f;
    }
    float3 base = float3(uint3(in.word>>16,in.word>>8,in.word) & 255u)/255.f;
    float3 eye = in.eye.xyz;
    float3 source = float3(0,in.eye.w >= 1.f ? 2.75f : 2.06f,0);
    float3 view = normalize(eye-p);
    float3 n = normalize(cross(dfdx(p),dfdy(p)));
    if (dot(n,view)<0.f) n = -n;
    if (kind == 255u) {
        float2 uv = p.xy*float2(1.77778f,1.f);
        float3 sky = twilight(uv,in.eye.w);
        float d = length(uv-float2(0,.42f));
        sky += float3(.96f,.46f,.07f)*exp(-5.1f*d);
        return float4(sky,1.f);
    }

    float3 key = normalize(float3(-.7f,.86f,.24f));
    float3 gold = float3(1.f,.43f,.065f);
    float3 light = source-p;
    float diffuse = saturate(dot(n,key));
    float rim = pow(1.f-saturate(dot(view,n)),3.f);
    float3 color = base*(float3(.31f,.31f,.56f)+diffuse*float3(.47f,.94f,1.1f));
    color += rim*float3(.26f,.32f,.53f);
    color += gold*(.16f+1.5f*saturate(dot(n,normalize(light))))/(.64f+dot(light,light));
    if (kind == 3u && n.y>.9f) {
        float r = length(p.xz);
        float theta = atan2(p.z,p.x);
        float rings = min(abs(r-1.31f),abs(r-.78f));
        float stripe = 1.f-smoothstep(.012f,.027f,rings);
        float runes = smoothstep(.87f,.96f,cos(theta*32.f))*step(.96f,r)*step(r,1.18f);
        color += gold*(stripe+runes+exp(-rings*12.f)+.86f*exp(-r*2.3f));
    } else if (kind == 4u) {
        float cut = .5f+.5f*sin(dot(n,float3(11,3,7)));
        float pulse = exp(-3.2f*length(p-source));
        color = mix(float3(.91f,.13f,.035f),float3(1.f,.83f,.25f),cut);
        color += float3(1.f,.87f,.48f)*(1.6f*rim+2.8f*pulse+.82f*diffuse);
    } else if (kind == 5u) {
        color = base+float3(.26f,.33f,.23f)*(rim+diffuse);
    }
    float3 ray = eye-source;
    float glow = length(cross(view,ray));
    if (dot(view,p-source)<0.f) color += gold*.82f*exp(-glow*1.6f);
    color = mix(color,float3(.16f,.14f,.36f),.73f*smoothstep(1.f,3.7f,-p.y));
    return float4(color,1.f);
}
