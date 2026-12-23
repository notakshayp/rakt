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
    tone += float3(.31f,.46f,.57f)*sky + float3(.6f,.31f,.075f)*fire + float3(.93f,.80f,.51f)*gleam;
    float patina = fbm(st*14.f)+.3f*fogNoise(st*135.f);
    tone = mix(tone*.79f,float3(.085f,.15f,.129f),smoothstep(.65f,.99f,patina)*.8f);
    tone += .08f*(fogNoise(st*271.f)-.5f);
    float2 cell = st*float2(34,28);
    float2 drop = (fract(cell)-.5f)*float2(5.8f,4.7f);
    if (hash21(floor(cell))>.8f && dot(drop,drop)<1.f) {
        tone *= .66f+.3f*drop.y;
        tone += .9f*exp(-14.f*dot(drop+float2(.3f,.42f),drop+float2(.3f,.42f)));
    }
    return tone;
}

// Two staggered rain fields. Each impact gets a new position and speed.
// Radius stays inside its cell, so a wave dies before the cell boundary.
float3 slateDrop(float2 p, float time, float footprint) {
    float2 tile = floor(p);
    float h = hash21(tile);
    float clock = time*(1.07f+.68f*h)+fract(h*127.f);
    float age = fract(clock);
    float2 key = tile+floor(clock)*float2(17,29);
    float2 d = fract(p)-.5f-.32f*(float2(hash21(key),hash21(key+7.f))-.5f);
    float r = length(d);
    float x = (r-.292f*age)*96.f;
    float live = smoothstep(0.f,.10f,age)*(1.f-age)*(1.f-age);
    float band = exp(-.046f*x*x)*live*(1.f-smoothstep(.006f,.028f,footprint));
    float crest = saturate(cos(x));
    return float3(d/max(r,.001f)*sin(x),crest*crest*crest)*band;
}

// Metal's reflection buffer stores the unlit face color and a surface code.
float3 slateMirror(texture2d<float> mirror, float2 coord) {
    constexpr sampler s(filter::linear,address::clamp_to_edge);
    float4 sampleColor = mirror.sample(s,coord,level(0.f));
    float3 c = mix(float3(.63f,.74f,.86f),sampleColor.rgb,saturate(sampleColor.a*255.f));
    float lamp = smoothstep(.68f,.98f,c.r)*smoothstep(.18f,.58f,c.r-c.b);
    return c+float3(1.28f,.64f,.14f)*lamp;
}

// A wet surface stretches reflected lights along the viewing direction.
float rippleGlint(float3 source, float3 w, float3 ray, float2 slope, float roughness) {
    float3 delta = source-w;
    float d2 = dot(delta,delta);
    if (d2>=25.f) return 0.f;
    float3 h = normalize(normalize(delta)-ray);
    float2 drift = h.xz+.14f*slope;
    float2 axis = ray.xz*rsqrt(max(dot(ray.xz,ray.xz),.001f));
    float2 offset = float2(dot(drift,axis),dot(drift,float2(-axis.y,axis.x)));
    offset /= float2(.165f,.043f)*(.5f+1.5f*roughness);
    float falloff = saturate(1.f-d2*.04f);
    return falloff*falloff/(1.f+.32f*d2)/(1.f+dot(offset,offset));
}

float3 pathColor(float3 w, float2 uv, float time, texture2d<float> mirror, float3 base, float3 ray, float footprint) {
    float nv = saturate(-ray.y);
    float2 p = w.xz;
    float detail = 1.f-smoothstep(.006f,.023f,footprint);
    float2 grid = (p+float2(2.70f,3.65f))/float2(.90f,.70f);
    float2 local = fract(grid)-.5f;
    float seed = hash21(floor(grid));
    float2 gap = (.5f-abs(local))*float2(.90f,.70f)-float2(.0115f,.0165f);
    float grain = (fogNoise(p*172.f)-.5f)*detail;
    float chips = fogNoise(p*57.f);
    float edge = min(gap.x,gap.y)-.016f*chips*chips-.009f*grain;
    float open = smoothstep(-.003f,.005f,edge)*smoothstep(-.012f,-.001f,w.y);
    if (open < .001f) return float3(.018f,.023f,.028f)*(1.63f+1.15f*chips);

    // Foliation runs across the grain. A broken fault sometimes crosses a slab.
    float warp = fbm(p*5.7f)-.5f;
    float strata = fbm(float2(p.x*6.f,p.y*31.f+p.x*9.f)+warp*2.f+seed*13.f);
    float mineral = 1.f-smoothstep(.005f,.038f,abs(strata-.62f));
    float fault = abs(local.y+local.x*(seed*2.4f-1.2f)+.34f*warp+.038f*(chips-.5f)+fract(seed*7.f)-.5f);
    float crack = (1.f-smoothstep(.002f,.012f,fault))*smoothstep(.37f,.63f,seed+warp)*detail;
    float worn = 1.f-smoothstep(.002f,.042f,edge);
    float moss = smoothstep(.54f,.83f,strata+.31f*chips+.22f*warp)*worn;
    float3 rock = mix(base,float3(.26f,.26f,.27f),.42f)*(.53f+.54f*strata+.34f*grain);
    rock += float3(.078f,.086f,.082f)*(mineral*detail+.84f*worn);
    rock = mix(rock,float3(.084f,.145f,.075f),moss);

    float low = fbm(p*float2(1.75f,2.32f))+.34f*warp+.12f*(strata-.5f)+.10f*grain;
    float pool = smoothstep(.33f,.537f,low)*(1.f-.78f*worn);
    float rough = saturate(.74f+.36f*(strata-.5f)+.26f*grain-.64f*pool);
    float3 rain = slateDrop(p*1.56f,time,footprint)+slateDrop(p*1.97f+8.73f,time+.41f,footprint);
    rain *= pool;
    float wind = fogNoise(p*float2(7,52)+time*float2(.41f,-1.15f))-.5f;
    float2 slope = float2(warp+.33f*grain,wind+.28f*grain);
    float2 jitter = slope*(.27f+rough)*float2(.017f,.045f)+rain.xy*float2(.014f,.036f);
    float2 at = float2(uv.x,1.f-uv.y)+jitter;
    float2 blur = float2(.005f,.021f)*rough;
    float3 sharp = slateMirror(mirror,at);
    float3 soft = slateMirror(mirror,at+blur)+slateMirror(mirror,at-blur);
    blur *= float2(-.87f,2.15f);
    soft += slateMirror(mirror,at+blur)+slateMirror(mirror,at-blur);
    float3 image = mix(sharp,soft*.25f,.15f+.76f*rough);

    // Water's normal-incidence reflectance is about two percent.
    float grazing = saturate(1.f-nv+.06f*wind+.14f*rain.y);
    float fresnel = .0204f+.9796f*grazing*grazing*grazing*grazing*grazing;
    float reflectance = fresnel*(.32f+.68f*pool)*(1.f-.46f*rough);
    rock *= 1.f-.31f*pool;
    float3 result = sqrt(mix(rock*rock,image*image,reflectance));
    float glint = 0.f;
    float2 slopeAt = slope+rain.xy*.75f;
    for(int side=-1;side<=1;side+=2) {
        float z = clamp(floor((w.z+3.3f)/2.8f)+1.f,0.f,6.f)*2.8f-3.3f;
        glint += rippleGlint(float3(2.52f*side,1.16f,z),w,ray,slopeAt,rough);
        glint += rippleGlint(float3(1.61f*side,1.93f,7.54f),w,ray,slopeAt,rough);
        glint += rippleGlint(float3(1.03f*side,1.32f,13.32f),w,ray,slopeAt,rough);
    }
    result += float3(1.f,.54f,.16f)*glint*(.35f+pool*1.85f);
    result += float3(.47f,.61f,.72f)*rain.z*(.3f+.7f*grazing);
    return mix(float3(.014f,.020f,.026f),result,open*(1.f-.84f*crack));
}

// A finite local light. Squared falloff reaches zero at its range.
float lampFalloff(float3 w, float3 normal, float3 lamp, float reach) {
    float3 delta = lamp-w;
    float d2 = dot(delta,delta);
    float edge = saturate(1.f-d2/(reach*reach));
    float cosine = saturate(dot(normal,delta)*rsqrt(d2+.001f));
    return edge*edge*(.12f+.88f*cosine)/(.24f+d2);
}

// Evaluate the two adjacent rows on the near side of the path.
float lampsAt(float3 w, float3 n) {
    if (abs(w.x)>5.2f || w.y>5.f || w.y< -2.f || w.z < -6.f || w.z>16.5f) return 0.f;
    float x = w.x < 0.f ? -1.f : 1.f;
    float value = 0.f;
    int row = int(floor((w.z+3.3f)/2.8f));
    for(int j=row;j<=row+1;++j) {
        if (j>=0 && j<=6) value += lampFalloff(w,n,float3(2.52f*x,1.16f,2.8f*j-3.3f),2.65f);
    }
    for(int side=-1;side<=1;side+=2) {
        value += lampFalloff(w,n,float3(1.61f*side,1.93f,7.54f),2.55f);
        value += lampFalloff(w,n,float3(1.03f*side,1.32f,13.32f),2.35f);
    }
    return value;
}

// Short-range contact shading. Reject silhouettes with large depth discontinuities.
float contact(depth2d<float> z, float2 coord,float d,float nearPlane) {
    constexpr sampler s(filter::nearest,address::clamp_to_edge);
    float sum = 0.f;
    float2 uv = coord/float2(z.get_width(),z.get_height());
    float2 off = float2(.008f,0.f)*clamp(4.f/max(d,.1f),.36f,1.6f);
    for (int k=0;k<8;k++) {
        float q = nearPlane/max(z.sample(s,uv+off*float2(1,1.778f)),.0001f);
        float dif = d-q;
        sum += smoothstep(.013f,.11f,dif)*(1.f-smoothstep(.16f,.55f,dif));
        off = float2(.707107f*(off.x+off.y),.707107f*(off.y-off.x));
    }
    return 1.f-.078f*sum;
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
    float3 surface = cross(dfdx(w),dfdy(w));
    float3 n = surface*rsqrt(max(1e-18f,dot(surface,surface)));
    if (dot(n,ray)>0.f) n = -n;
    float3 sun = normalize(float3(-.64f,.16f,.78f));
    float2 cloud = float2(atan2(ray.x,ray.z)*5.f+.14f*t,ray.y*11.f);
    float mist = fbm(cloud);
    if (group==0) {
        float overcast = fbm(ray.xz*3.4f/(.28f+abs(ray.y))+t*.025f);
        color = mix(float3(.96f,.86f,.74f),float3(.24f,.32f,.41f),saturate(.15f+ray.y*1.94f));
        color = mix(color,float3(.84f,.83f,.79f),smoothstep(.34f,.83f,mist*.4f+overcast*.6f));
        color += float3(.5f,.28f,.08f)*pow(saturate(dot(sun,ray)),20.f);
    } else if (group==1) {
        float2 slope = float2(atan2(ray.x,ray.z)*39.f,ray.y*31.f);
        float ravine = fbm(slope+fbm(slope*.52f)*3.f);
        float trees = fbm(slope*9.f);
        color *= (.55f+.72f*ravine+.29f*trees)*float3(.81f,.94f,.78f);
        color = mix(color,float3(.62f,.69f,.69f),saturate(.18f+mist*.38f-ray.y*1.32f+ravine*.22f));
    } else {
        float shadowLight = visibility(w,light,shadow);
        float2 tex = float2(w.x+w.z,w.y);
        float grain = hash21(floor(tex*190.f));
        if (group==2) {
            color = pathColor(w,uv,t,mirror,color,ray,d/(size.x*c.side.w/320.f));
        } else if (group==3 && w.x>-1.95f && w.y<2.35f) {
            color = brass(w,c,color);
        } else if (group==4 || group==7 || group==3) {
            float warp = fogNoise(tex*float2(6,2));
            float streak = fbm(tex*float2(51,4)+warp*3.f);
            float rings = sin(tex.x*144.f+fogNoise(tex*float2(7,1))*37.f);
            color *= (.82f-.29f*streak-.12f*grain+.06f*rings)*float3(.91f,1.06f,1.17f);
            color += float3(.15f,.09f,.055f)*smoothstep(.58f,.74f,streak);
        } else if (group==6 || group==10) {
            float moss = fbm(tex*float2(5,9))+.15f*grain;
            color = mix(color,mix(float3(.035f,.11f,.08f),float3(.34f,.51f,.17f),grain),smoothstep(.55f,.87f,moss));
        } else if (group==8) {
            float veins = fbm(tex*float2(26,7));
            float mottled = fbm(tex*float2(7,5)+w.z*.9f);
            color = mix(color,float3(.13f,.26f,.082f),.17f);
            color *= (.49f+.49f*veins+.5f*mottled)*float3(.96f,.96f,.70f);
            color += float3(.23f,.25f,.055f)*shadowLight*smoothstep(.49f,.81f,veins);
        } else if (group==11) {
            float cascade = fbm(float2(w.z*18.f,(w.y+t*5.7f)*2.25f));
            float streak = fbm(float2(w.z*41.f,(w.y+t*5.7f)*1.3f));
            color = mix(color*.48f,float3(.90f,.92f,.91f),cascade*.72f+.32f*streak);
        }
        // Contact darkening and local diffuse lighting stay in world space.
        float ao = d<14.f ? contact(depth,pos.xy,d,c.forward.w) : 1.f;
        float warm = lampsAt(w,n);
        if (group==2 || group==4 || group==6 || group==7 || group==8 || group==10) {
            float direct = saturate(dot(n,sun));
            float skylight = .65f+.35f*saturate(n.y);
            color *= float3(.73f,.84f,.89f)*skylight + shadowLight*(.17f+direct)*float3(.75f,.59f,.39f);
            color += shadowLight*pow(saturate(dot(n,normalize(sun-ray))),48.f)*float3(.32f,.25f,.13f);
        }
        if (group!=5) {
            color *= ao;
            color += warm*(color+.11f)*float3(1.54f,.72f,.24f)*ao;
        }
        float fog = 1.f-exp(-max(0.f,d-4.f)*(group>=10 ? .033f : .040f));
        color = mix(color,float3(.39f,.48f,.52f),fog);
        if (group>=10) {
            float spray = saturate(.15f-w.y*.12f+.32f*fbm(w.zy*.52f+t*.18f));
            color = mix(color,float3(.73f,.82f,.85f),spray*.64f);
        }
    }
    float haze = saturate(d*.041f);
    float halo = 1.f/(1.f+(1.f-dot(ray,sun))*36.f);
    float axis = ray.x-ray.z*sun.x/sun.z+.67f*(ray.y-sun.y);
    float beam = exp(-abs(axis)*4.9f)*fogNoise(float2(axis*34.f,t*.062f));
    color += haze*(float3(.063f,.084f,.108f)+float3(.68f,.42f,.19f)*(halo+.52f*beam));
    float bloom=0.f;
    for (int i=0;i<2;i++) {
        float signX = i==0 ? -1.f : 1.f;
        for (int j=0;j<7;j++)
            bloom += lantern(float3(signX*2.52f,1.16f,2.8f*j-3.3f),dir,d,c,depth);
        bloom += lantern(float3(signX*1.61f,1.93f,7.54f),dir,d,c,depth);
        bloom += lantern(float3(signX*1.03f,1.32f,13.32f),dir,d,c,depth);
    }
    if (c.state.x>0) bloom += lantern(float3(0,1.42f,13.53f),dir,d,c,depth);
    color += bloom*float3(.99f,.46f,.10f);
    float2 uvRain = uv + float2(.02f*c.eye.x,0);
    float rain = rainfall(uvRain,t,1.f)+.57f*rainfall(uvRain+.3f,t,1.77f);
    color += float3(.24f,.29f,.33f)*rain*saturate(11.6f-c.eye.z);
    // Shoulder compression on the display-referred scene avoids clipped sun shafts.
    color *= 1.f-.68f*pow(length(uv-.5f),3.f);
    color = mix(float3(dot(color,float3(.2126f,.7152f,.0722f))),color,.88f);
    color = max(color-.017f,0.f)*1.14f;
    float3 bright = max(color-.61f,0.f);
    color = min(color,.61f)+bright/(1.f+bright*2.56f);
    color += float3(.002f,.011f,.015f);
    color += (hash21(pos.xy)-.5f)*.013f;
    return float4(max(color,float3(.008f,.022f,.044f)),1);
}
