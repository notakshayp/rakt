#include <metal_stdlib>
using namespace metal;

struct Camera {
    float4 eye, side, up, forward, state;
};
struct Face {
    float4 position [[position]];
    uint word [[flat]];
};

float3 unpackRGB(uint value) {
    return float3(uint3(value >> 16, value >> 8, value) & 255u) / 255.0f;
}

float4 projectPoint(float3 p, constant Camera &c) {
    float3 v = p - c.eye.xyz;
    return float4(dot(v,c.side.xyz)*c.side.w/160.f, dot(v,c.up.xyz)*c.side.w/90.f,
                  c.forward.w, dot(v,c.forward.xyz));
}

vertex Face drawWorld(uint i [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                      constant Camera &c [[buffer(1)]]) {
    uint4 entry = vertices[i];
    uint group = entry.w >> 24;
    float3 p = as_type<float3>(entry.xyz);
    float4 pos = projectPoint(p,c);
    // A submerged mirror sees through paving but still sees lamps and walls.
    if (group == 2 && c.eye.y < 0) pos = float4(0,0,1,-1);
    return {pos,entry.w};
}

fragment float4 recordSurface(Face v [[stage_in]]) {
    return float4(unpackRGB(v.word), float(v.word >> 24) / 255.f);
}

vertex float4 coverScreen(uint i [[vertex_id]]) {
    return float4(i == 1 ? 3.f : -1.f, i == 2 ? 3.f : -1.f, 0, 1);
}

float hash21(float2 uv) {
    float3 p = fract(uv.xyx*float3(.1031f,.1030f,.0973f));
    p += dot(p,p.yzx + 33.33f);
    return fract((p.x+p.y)*p.z);
}

float fogNoise(float2 uv) {
    float2 p = floor(uv);
    float2 f = fract(uv);
    f = f*f*(3.f-2.f*f);
    return mix(mix(hash21(p),hash21(p+float2(1,0)),f.x),
               mix(hash21(p+float2(0,1)),hash21(p+1.f),f.x),f.y);
}

float fbm(float2 uv) {
    return fogNoise(uv)*.55f + fogNoise(uv*2.39f + 5.f)*.29f + fogNoise(uv*6.3f)*.16f;
}

float visibility(float3 world, constant Camera &light, depth2d<float> shadow) {
    float4 pos = projectPoint(world,light);
    float2 st = pos.xy/max(pos.w,.001f)*float2(.5f,-.5f)+.5f;
    if (pos.w<.2f || any(st<0.f) || any(st>1.f)) return 1.f;
    constexpr sampler s(filter::linear, address::clamp_to_edge, compare_func::greater_equal);
    float z = pos.z/(pos.w-.067f);
    float2 spread = 1.f/float2(shadow.get_width(),shadow.get_height());
    return .25f*(shadow.sample_compare(s,st+spread*float2(-.75f,.25f),z)
                +shadow.sample_compare(s,st+spread*float2(.75f,-.25f),z)
                +shadow.sample_compare(s,st+spread*float2(-.25f,-.75f),z)
                +shadow.sample_compare(s,st+spread*float2(.25f,.75f),z));
}

float3 brass(float3 p, constant Camera &c, float3 diffuse) {
    float2 d = float2(p.x+1.12f,2.34f-p.y);
    float a = c.up.w;
    float2 xy = float2(dot(d,float2(cos(a),-sin(a))),dot(d,float2(sin(a),cos(a))));
    float h = xy.y, r = length(float2(xy.x,p.z-5.1f));
    if (r<.04f || r>.495f || h<0 || h>.891f) return diffuse;
    float phi = atan2(p.z-5.1f,xy.x);
    float2 st = float2(phi*.31f,h);
    float wear = fbm(st*20.f)+.13f*fogNoise(st*410.f);
    float v = atan2(c.eye.z-5.1f,c.eye.x+1.12f);
    float ray = 2.f*phi-v+.10f*(wear-.5f);
    float key = cos(ray+1.93f);
    float gleam = 1.f/(1.f+max(0.f,1.f-key)*310.f);
    float sky = 1.f/(1.f+(1.f-cos(ray+3.06f))*42.f);
    float fire = 1.f/(1.f+(1.f-cos(ray+.61f))*50.f);
    bool rim = (h>.30f && h<.334f) || (h>.654f && h<.68f) || h>.83f || (h>.23f && h<.26f);
    float edge = rim ? .35f+.30f*cos(h*510.f+wear) : 0.f;
    float streak = sin(ray*3.f)*.09f+sin(ray*9.f)*.04f;
    float3 tone = mix(float3(.13f,.06f,.04f),float3(1.f,.72f,.31f),
                      saturate(.36f+.31f*key+streak+edge+(wear-.5f)*.47f));
    bool engraved = h>.45f && h<.626f && r>.272f+(h-.33f)*.1515f;
    tone = mix(tone,diffuse,engraved ? .87f : .12f);
    tone = mix(tone,float3(.09f,.3f,.27f),saturate((.38f-wear)*2.3f));
    tone += float3(.44f,.65f,.88f)*sky + float3(.77f,.44f,.1f)*fire + float3(1.f,.98f,.74f)*gleam;
    float2 cell = st*float2(34,28);
    float2 drop = (fract(cell)-.5f)*float2(5.8f,4.7f);
    if (hash21(floor(cell))>.8f && dot(drop,drop)<1.f) {
        tone *= .66f+.3f*drop.y;
        tone += .9f*exp(-14.f*dot(drop+float2(.3f,.42f),drop+float2(.3f,.42f)));
    }
    return tone;
}

float3 pathColor(float3 w, float2 uv, float time, texture2d<float> mirror, float3 base) {
    constexpr sampler s(filter::linear,address::clamp_to_edge);
    float2 p = w.xz;
    float grain = hash21(floor(p*215.f));
    float wet = fbm(p*float2(3,4))*.78f+.17f*fogNoise(p*26.f)+.05f*grain;
    float pool = smoothstep(.34f,.61f,wet);
    float2 cell = p*2.15f;
    float phase = fract(time*1.34f+hash21(floor(cell)));
    float2 offset = fract(cell)-.5f;
    float r = length(offset)-phase*.44f;
    float wave = (1.f-phase)*exp(-abs(r)*58.f);
    float ripple = fogNoise(p*float2(5,34)+time*float2(1,-1))-.5f;
    float2 delta = float2(.003f*ripple,.013f*ripple)+.0018f*(grain-.5f)+.036f*offset*wave;
    float4 reflected = mirror.sample(s,float2(uv.x,1.f-uv.y)+delta);
    float3 image = reflected.a<.001f ? float3(.68f,.79f,.88f) : reflected.rgb;
    float3 stone = base*(.4f+wet*.48f);
    stone = mix(stone,image,.14f+.50f*pool);
    float2 trail = float2((abs(w.x)-1.82f+ripple*.4f)*3.f,(p.y-3.2f)*.65f);
    stone += float3(.74f,.31f,.08f)*(.28f+pool*.8f)/(1.f+dot(trail,trail));
    return stone * (w.y<-.009f ? .32f : 1.f) + wave*.19f+grain*.041f;
}

// The source must be visible in the geometry buffer before its glow is added.
float lantern(float3 p, float3 dir, float distance, constant Camera &c, depth2d<float> depths) {
    float4 proj = projectPoint(p,c);
    float2 uv = proj.xy/max(proj.w,.01f)*float2(.5f,-.5f)+.5f;
    if (proj.w <= .1f || any(uv < 0.f) || any(uv >= 1.f)) return 0;
    float3 axis = p-c.eye.xyz;
    float radius = length(dir*proj.w-axis);
    if (radius>2.f || distance+.5f<proj.w) return 0;
    constexpr sampler s(filter::nearest,address::clamp_to_edge);
    if (depths.sample(s,uv)>proj.z/max(.05f,proj.w-.28f)) return 0;
    return .46f*exp(-radius*radius*3.5f)+.58f*exp(-radius*radius*45.f);
}

float rainfall(float2 p, float time, float size) {
    p.x += .21f*p.y;
    p *= float2(104.f,11.f)*size;
    float speed = time*(5.f+3.f*hash21(float2(floor(p.x),1.f)));
    p.y -= speed;
    float h = hash21(floor(p));
    float2 d = fract(p)-float2(.12f+.76f*fract(h*37.f),.5f);
    return h>.68f ? exp(-abs(d.x)*46.f)*saturate(.8f-abs(d.y)*2.8f) : 0.f;
}

fragment float4 developScene(float4 pos [[position]], constant Camera &c [[buffer(0)]],
        constant Camera &light [[buffer(1)]], device const uint *overlay [[buffer(2)]],
        texture2d<float> scene [[texture(0)]], depth2d<float> depth [[texture(1)]],
        texture2d<float> mirror [[texture(2)]], depth2d<float> shadow [[texture(3)]]) {
    float2 size = float2(scene.get_width(),scene.get_height());
    float2 uv = pos.xy/size;
    uint2 xy = uint2(uv*float2(320,180));
    uint label = overlay[(179u-xy.y)*320u+xy.x];
    if (label!=0) return float4(unpackRGB(label),1);
    float4 data = scene.read(uint2(pos.xy));
    uint group = uint(round(data.a*255.f));
    float d = c.forward.w/max(depth.read(uint2(pos.xy)),.0001f);
    float2 centered = (uv-.5f)*float2(320,-180)/c.side.w;
    float3 dir = c.forward.xyz+centered.x*c.side.xyz+centered.y*c.up.xyz;
    float3 w = c.eye.xyz + dir*d;
    float t = c.eye.w;
    float3 color = data.rgb;
    float3 ray = normalize(dir);
    float2 cloud = float2(atan2(ray.x,ray.z)*5.f+.14f*t,ray.y*11.f);
    float mist = fbm(cloud);
    if (group==0) {
        color = mix(float3(1,.76f,.58f),float3(.17f,.33f,.46f),saturate(.23f+ray.y*2.18f));
        color += float3(.29f,.35f,.4f)*smoothstep(.32f,.82f,mist);
    } else if (group==1) {
        color = mix(color,float3(.58f,.72f,.76f),saturate(.35f+mist*.38f-ray.y*1.5f));
    } else {
        float shadowLight = visibility(w,light,shadow);
        float2 tex = float2(w.x+w.z,w.y);
        float grain = hash21(floor(tex*190.f));
        if (group==2) {
            color = pathColor(w,uv,t,mirror,color);
        } else if (group==3 && w.x>-1.95f && w.y<2.35f) {
            color = brass(w,c,color);
        } else if (group==4 || group==7 || group==3) {
            float warp = fogNoise(tex*float2(6,2));
            float streak = fbm(tex*float2(51,4)+warp*3.f);
            color *= .98f-.3f*streak-.09f*grain;
            color += float3(.15f,.09f,.055f)*smoothstep(.58f,.74f,streak);
        } else if (group==6 || group==10) {
            float moss = fbm(tex*float2(5,9))+.15f*grain;
            color = mix(color,mix(float3(.035f,.11f,.08f),float3(.34f,.51f,.17f),grain),smoothstep(.55f,.87f,moss));
        } else if (group==8) {
            float veins = fbm(tex*float2(26,7));
            color *= .82f+.36f*veins;
            color += float3(.23f,.25f,.055f)*shadowLight*smoothstep(.49f,.81f,veins);
        } else if (group==11) {
            float cascade = fbm(float2(w.z*18.f,(w.y+t*5.7f)*2.25f));
            color = mix(color,float3(.96f,1,1),cascade*.89f);
        }
        if (group==2 || group==4 || group==6 || group==7 || group==8) {
            color *= mix(float3(.57f,.68f,.77f),float3(1.17f,1.08f,.93f),shadowLight);
            color += shadowLight*float3(.055f,.045f,.024f);
        }
        float fog = saturate((d-3.f)*(group>=10 ? .015f : .034f));
        color = mix(color,float3(.36f,.55f,.665f),fog);
        if (group>=10) {
            float spray = saturate(.15f-w.y*.12f+.32f*fbm(w.zy*.52f+t*.18f));
            color = mix(color,float3(.78f,.89f,.92f),spray);
        }
    }
    float haze = saturate(d*.065f);
    float3 sun = normalize(float3(-.64f,.16f,.78f));
    float halo = 1.f/(1.f+(1.f-dot(ray,sun))*36.f);
    float axis = ray.x-ray.z*sun.x/sun.z+.67f*(ray.y-sun.y);
    float beam = exp(-abs(axis)*4.9f)*fogNoise(float2(axis*34.f,t*.062f));
    color = (color-.16f)*1.16f+float3(.10f,.155f,.21f);
    color += haze*(float3(.12f,.16f,.2f)+float3(.83f,.51f,.19f)*(halo+.62f*beam));
    float bloom=0.f;
    for (int i=0;i<2;i++) {
        float signX = i==0 ? -1.f : 1.f;
        for (int j=0;j<7;j++)
            bloom += lantern(float3(signX*2.52f,1.16f,2.8f*j-3.4f),dir,d,c,depth);
        bloom += lantern(float3(signX*1.61f,1.93f,7.54f),dir,d,c,depth);
        bloom += lantern(float3(signX*1.03f,1.32f,13.32f),dir,d,c,depth);
    }
    if (c.state.x>0) bloom += lantern(float3(0,1.42f,13.53f),dir,d,c,depth);
    color += bloom*float3(.96f,.44f,.095f);
    float2 uvRain = uv + float2(.02f*c.eye.x,0);
    float rain = rainfall(uvRain,t,1.f)+.57f*rainfall(uvRain+.3f,t,1.77f);
    color += float3(.24f,.29f,.33f)*rain*saturate(11.6f-c.eye.z);
    color *= 1.f-.52f*pow(length(uv-.5f),3.f);
    color += (hash21(pos.xy)-.5f)*.013f;
    return float4(max(color,float3(.008f,.022f,.044f)),1);
}
