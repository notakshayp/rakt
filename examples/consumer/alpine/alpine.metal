#include <metal_stdlib>
using namespace metal;

// Sixteen-byte vertices: position, then material, octahedral normal, extra.
// Normals and light are baked per vertex, so tiers share shading as well as
// positions. Nothing here knows which tier is being drawn.
struct Camera { float4 eye, side, up, forward; };
struct Face {
    float4 clip [[position]];
    float3 point;
    float3 normal;
    float tint;
    float light;
    float4 eye [[flat]];
    uint kind [[flat]];
};

constant float3 SUN = float3(-.7651f,.5203f,-.3795f);
constant float3 WARM = float3(1.f,.88f,.72f);

vertex Face drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                      constant Camera &c [[buffer(1)]]) {
    uint4 entry = vertices[id];
    float3 p = as_type<float3>(entry.xyz);
    float3 q = p-c.eye.xyz;
    uint kind = entry.w>>24;
    float4 clip = float4(dot(q,c.side.xyz)*c.side.w/160.f,dot(q,c.up.xyz)*c.side.w/90.f,
                         c.forward.w,dot(q,c.forward.xyz));
    if (kind == 255u) {
        // The sky triangle carries its view ray in place of a position.
        clip = float4(p.xy,1e-7f,1.f);
        p = c.forward.xyz+c.side.xyz*p.x*160.f/c.side.w+c.up.xyz*p.y*90.f/c.side.w;
    }
    float2 o = (float2((entry.w>>16)&255u,(entry.w>>8)&255u)-128.f)/127.f;
    float3 n = float3(o.x,1.f-abs(o.x)-abs(o.y),o.y);
    if (n.y < 0.f) n.xz = (1.f-abs(n.zx))*select(float2(-1.f),float2(1.f),n.xz >= 0.f);
    uint extra = entry.w&255u;
    bool ground = kind == 1u;
    return {clip,p,normalize(n),ground ? 0.f : float(extra>>4)/15.f,
            ground ? float(extra)/255.f : float(extra&15u)/15.f,c.eye,kind};
}

float hash21(float2 p) {
    float3 a = fract(p.xyx*float3(.1031f,.1030f,.0973f));
    a += dot(a,a.yzx+33.33f);
    return fract((a.x+a.y)*a.z);
}

float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f*f*(3.f-2.f*f);
    return mix(mix(hash21(i),hash21(i+float2(1,0)),f.x),
               mix(hash21(i+float2(0,1)),hash21(i+float2(1,1)),f.x),f.y);
}

float fbm(float2 p, int octaves) {
    float sum = 0.f, gain = .5f;
    for (int i=0; i<octaves; ++i) {
        sum += gain*noise(p);
        p = float2(1.62f*p.x+1.18f*p.y,1.62f*p.y-1.18f*p.x)+13.7f;
        gain *= .5f;
    }
    return sum;
}

// The land's own lattice hash and height field, with fewer octaves. Lake
// reflections march through it because the draw path has no second view.
float lattice(int2 q) {
    ulong h = ulong(q.x+1000000)*0x9e3779b97f4a7c15ul+ulong(q.y+1000000)*0xc2b2ae3d27d4eb4ful;
    h = (h^(h>>29))*0xbf58476d1ce4e5b9ul;
    h ^= h>>32;
    return float(uint(h&0xfffffful))/16777216.f;
}

float worldNoise(float2 p) {
    int2 i = int2(floor(p));
    float2 f = p-floor(p);
    f = f*f*f*(f*(f*6.f-15.f)+10.f);
    return mix(mix(lattice(i),lattice(i+int2(1,0)),f.x),mix(lattice(i+int2(0,1)),lattice(i+int2(1,1)),f.x),f.y);
}

float relief(float2 p) {
    float d = abs(p.x-170.f*sin(p.y/610.f)-55.f*sin(p.y/233.f+1.f));
    float wall = max(smoothstep(90.f,1250.f,d),smoothstep(1700.f,4300.f,p.y));
    float2 q = p/1150.f+float2(3.7f,1.9f);
    float r = 0.f, gain = .54f, weight = 1.f;
    for (int i=0; i<4; ++i) {
        float n = 1.f-abs(worldNoise(q)*2.f-1.f);
        n *= n*weight;
        r += n*gain;
        weight = saturate(n*1.9f);
        q = float2(1.66f*q.x+1.21f*q.y+31.7f,1.66f*q.y-1.21f*q.x+11.9f);
        gain *= .47f;
    }
    float hero = length(float2(p.x+240.f,(p.y-4700.f)*.8f))/1500.f;
    float peak = 1750.f*exp(-hero*1.35f)*(.62f+.55f*r)*smoothstep(1250.f,2700.f,p.y);
    return -13.f+31.f*smoothstep(18.f,175.f,d)+wall*(70.f+980.f*r)+peak;
}

float3 heaven(float3 d) {
    float h = max(d.y,0.f);
    float3 color = mix(float3(.50f,.60f,.72f),float3(.075f,.165f,.36f),1.f-exp(-3.4f*h));
    float s = saturate(dot(d,SUN));
    color += WARM*(.16f*pow(s,5.f)+.30f*pow(s,60.f)+9.f*smoothstep(.99965f,.99985f,s));
    return color;
}

float3 clouds(float3 d, float3 color, float t) {
    if (d.y < .015f) return color;
    float2 p = d.xz/(d.y+.10f)*1.35f+float2(t*.004f,0.f);
    p += .35f*(float2(fbm(p*1.7f,4),fbm(p*1.7f+9.f,4))-.5f);
    float body = fbm(p*float2(1.f,1.7f)+4.f,7);
    float thick = smoothstep(.47f,.76f,body);
    float lit = saturate(.55f+2.1f*(body-fbm((p+SUN.xz*.12f)*float2(1.f,1.7f)+4.f,5)));
    return mix(color,mix(float3(.42f,.47f,.56f),float3(.98f,.94f,.89f),lit),
               thick*.88f*smoothstep(.015f,.20f,d.y));
}

// Aerial perspective. Denser low in the valley and warmer toward the sun.
float3 haze(float3 color, float3 eye, float3 p) {
    float3 ray = p-eye;
    float far = length(ray);
    float3 d = ray/far;
    float drop = d.y*far/380.f;
    float column = abs(drop) < .001f ? 1.f : (1.f-exp(-drop))/drop;
    float amount = far*(.00005f+.00017f*exp(-max(eye.y,0.f)/380.f)*column);
    float3 through = exp(-amount*float3(.74f,1.f,1.38f));
    float3 air = mix(float3(.23f,.32f,.45f),float3(.60f,.50f,.39f),.7f*pow(saturate(dot(d,SUN)*.5f+.5f),4.f));
    return color*through+air*(1.f-through);
}

// Bend a normal by a scalar height without tangents. Uses screen derivatives.
float3 bump(float3 n, float3 p, float h) {
    float3 px = dfdx(p), py = dfdy(p);
    float3 a = cross(py,n), b = cross(n,px);
    float det = dot(px,a);
    float3 grad = sign(det)*(dfdx(h)*a+dfdy(h)*b);
    return normalize(max(abs(det),1e-6f)*n-grad);
}

// Octaves whose period falls under a few pixels only alias, so fade them out.
float keep(float period, float footprint) { return saturate(period/(footprint*2.5f)-1.f); }

float3 land(float3 p, thread float3 &n, float light, thread float &gloss) {
    float foot = max(length(dfdx(p)),length(dfdy(p)));
    float2 q = p.xz+p.y*float2(.55f,-.38f);
    float broad = fbm(p.xz*.0085f,4);
    float patchy = fbm(p.xz*.047f+7.f,5);
    float tuft = mix(.5f,fbm(p.xz*.62f,4),keep(1.6f,foot));
    float blade = mix(.5f,fbm(p.xz*float2(6.3f,5.1f),3),keep(.16f,foot));
    float3 grass = mix(float3(.040f,.052f,.020f),float3(.098f,.088f,.042f),smoothstep(.30f,.68f,patchy));
    grass = mix(grass,float3(.120f,.092f,.050f),.55f*smoothstep(.45f,.72f,broad));
    grass *= .50f+.62f*tuft+.45f*blade;
    float steep = 1.f-n.y;
    float strata = fbm(float2(dot(p,float3(.11f,.92f,.21f))*.055f,dot(p.xz,float2(.8f,.6f))*.006f),5);
    float cracks = mix(.5f,fbm(q*.31f,5),keep(3.f,foot));
    float grit = mix(.5f,fbm(q*2.9f,4),keep(.35f,foot));
    float3 rock = mix(float3(.028f,.028f,.030f),float3(.108f,.099f,.089f),saturate(strata*1.5f+.6f*cracks-.55f));
    rock *= .55f+.55f*cracks+.35f*grit;
    float scree = smoothstep(.10f,.25f,steep+.22f*(patchy-.5f))*smoothstep(110.f,260.f,p.y+90.f*(broad-.5f));
    float bare = max(smoothstep(.20f,.36f,steep+.20f*(tuft-.5f)+.24f*(patchy-.5f)),
                     smoothstep(280.f,430.f,p.y+190.f*(broad-.5f)));
    bare = max(bare,scree);
    // Isolated outcrops break up the meadows.
    bare = max(bare,smoothstep(.62f,.74f,patchy+.22f*(tuft-.5f))*.8f);
    float needles = smoothstep(.62f,.30f,light)*smoothstep(.30f,.16f,steep)*step(1.f,p.y);
    float3 base = mix(grass,float3(.052f,.038f,.024f)*(.6f+.7f*tuft),needles*.75f);
    base = mix(base,rock,bare);
    float cobble = mix(.5f,noise(p.xz*3.1f)*.6f+noise(p.xz*7.7f)*.4f,keep(.3f,foot));
    float shore = smoothstep(4.2f,1.0f,p.y+3.2f*(patchy-.5f)+1.2f*(tuft-.5f));
    base = mix(base,mix(float3(.034f,.032f,.029f),float3(.125f,.115f,.102f),cobble),shore);
    gloss = smoothstep(1.1f,.1f,p.y+.4f*(tuft-.5f));
    base *= 1.f-.55f*gloss;
    float snow = smoothstep(400.f,600.f,p.y+260.f*(broad-.5f)+110.f*(cracks-.5f)+160.f*(strata-.5f))
               * smoothstep(.50f,.34f,steep+.30f*(cracks-.5f)+.34f*(strata-.5f)+.30f*(patchy-.5f));
    float rough = (38.f*fbm(q*.013f,7)*smoothstep(110.f,330.f,p.y)+12.f*fbm(q*.055f,6))*max(bare,.18f);
    rough += 1.1f*cracks*bare+.16f*grit*bare+.16f*tuft*(1.f-bare)+.035f*blade+.09f*cobble*shore;
    n = bump(n,p,rough*(1.f-.55f*snow));
    return mix(base,float3(.40f,.43f,.48f),snow);
}

float3 mirrored(float3 p, float3 r) {
    float3 sky = clouds(r,heaven(r),0.f);
    float t = 14.f, last = 0.f;
    for (int i=0; i<22; ++i) {
        float3 q = p+r*t;
        float gap = q.y-relief(q.xz)-9.f*smoothstep(3.f,14.f,q.y)*(1.f-smoothstep(170.f,230.f,q.y));
        if (gap < 0.f) {
            t = mix(last,t,.5f);
            q = p+r*t;
            float h = q.y;
            float patches = fbm(q.xz*.03f,3);
            float3 c = mix(float3(.020f,.030f,.018f),float3(.105f,.098f,.048f),smoothstep(.56f,.74f,patches)*.55f);
            c = mix(c,float3(.075f,.070f,.064f),smoothstep(150.f,320.f,h));
            c = mix(c,float3(.34f,.37f,.42f),smoothstep(390.f,560.f,h+160.f*(patches-.5f)));
            return haze(c*(WARM*1.7f+float3(.30f,.36f,.46f)),p,q);
        }
        last = t;
        t += max(gap*.55f,t*.17f);
        if (t > 6500.f) break;
    }
    return sky;
}

float3 water(float3 p, float3 eye, float t) {
    float3 v = normalize(eye-p);
    float far = length(eye-p);
    float foot = max(length(dfdx(p.xz)),length(dfdy(p.xz)));
    float2 slope = float2(0);
    float freq = .21f, amp = .020f;
    float2 dir = float2(.8f,.6f);
    for (int i=0; i<7; ++i) {
        float2 q = p.xz*freq+dir*t*.30f*sqrt(freq)+float(i)*17.f;
        float e = .12f, c = noise(q);
        slope += float2(noise(q+float2(e,0))-c,noise(q+float2(0,e))-c)/e*amp*keep(1.f/freq,foot);
        dir = float2(dir.x*.29f-dir.y*.957f,dir.x*.957f+dir.y*.29f);
        freq *= 1.93f;
        amp *= .86f;
    }
    // Cat's paws. Wind roughens the lake in drifting bands.
    float gust = smoothstep(.38f,.66f,fbm(p.xz*float2(.0042f,.0105f)+t*.004f,4));
    slope *= .30f+1.25f*gust;
    float3 n = normalize(float3(-slope.x,1.f,-slope.y));
    float3 r = reflect(-v,n);
    r.y = max(abs(r.y),.004f);
    r = normalize(r);
    float3 mirror = mirrored(p,r);
    mirror = mix(mirror,heaven(normalize(r+float3(0,.35f,0))),.30f*gust*saturate(far*.002f));
    float f = .02f+.98f*pow(1.f-saturate(dot(v,n)),5.f);
    float d = abs(p.x-170.f*sin(p.z/610.f)-55.f*sin(p.z/233.f+1.f));
    float shallow = smoothstep(45.f,95.f,d);
    float3 deep = mix(float3(.006f,.026f,.031f),float3(.045f,.070f,.056f),shallow);
    return mix(deep,mirror,f)+WARM*1.6f*pow(saturate(dot(r,SUN)),500.f);
}

fragment float4 recordSurface(Face in [[stage_in]]) {
    float3 eye = in.eye.xyz, p = in.point;
    float3 color;
    if (in.kind == 255u) {
        float3 d = normalize(p);
        color = clouds(d,heaven(d),in.eye.w);
        color = mix(color,float3(.40f,.49f,.61f),smoothstep(.10f,-.02f,d.y)*.7f);
    } else if (in.kind == 5u) {
        color = haze(water(p,eye,in.eye.w),eye,p);
    } else {
        float3 n = normalize(in.normal);
        float3 view = normalize(eye-p);
        float foot = max(length(dfdx(p)),length(dfdy(p)));
        float3 base, shine = float3(0);
        float direct, open = 1.f;
        if (in.kind == 1u) {
            float gloss;
            base = land(p,n,in.light,gloss);
            direct = saturate(dot(n,SUN))*in.light;
            open = .42f+.58f*in.light;
            shine = WARM*gloss*.35f*pow(saturate(dot(normalize(view+SUN),n)),60.f)*in.light;
        } else if (in.kind == 2u) {
            // Break the solid boughs into sprays of needles while they are
            // resolved. Small footprints of the pattern would only shimmer.
            float near = keep(.20f,foot), mid = keep(.62f,foot);
            float3 q = p*float3(6.5f,8.f,6.5f);
            float spray = .55f*noise(q.xz+q.y*.7f)+.45f*noise(q.xy*1.9f+q.z*1.3f);
            float3 w = p*float3(2.3f,3.6f,2.3f);
            float clump = .5f*noise(w.xz+w.y*.8f)+.5f*noise(w.zy*1.6f+w.x);
            spray = mix(mix(.5f,clump,mid),.5f*(spray+clump),near);
            // Tips are lit more than the inner bough, so they thin out most.
            if (spray < mid*(.30f+.17f*in.light)) discard_fragment();
            float gold = step(.8f,in.tint);
            base = mix(float3(.011f,.021f,.013f),float3(.034f,.044f,.018f),in.tint*1.4f);
            base = mix(base,mix(float3(.120f,.066f,.014f),float3(.165f,.105f,.022f),in.tint*5.f-4.f),gold);
            base *= mix(1.f,.02f+1.8f*spray,mid);
            n = normalize(n+mid*1.7f*(float3(noise(q.xz*1.7f),noise(q.xy*1.7f+5.f),noise(q.zy*1.7f+9.f))-.5f));
            direct = (saturate(dot(n,SUN)*.75f+.25f)+.45f*pow(saturate(dot(-view,SUN)),4.f))*in.light*1.35f;
            open = .14f+.80f*in.light;
        } else if (in.kind == 3u) {
            base = float3(.070f,.052f,.040f)*(.5f+noise(float2(atan2(n.x,n.z)*6.f,p.y*2.5f)));
            direct = saturate(dot(n,SUN))*in.light;
            open = .5f;
        } else {
            float2 q = p.xz*1.1f+p.y*float2(.7f,-.9f);
            float broad = fbm(q,5), grit = mix(.5f,fbm(q*7.f,4),keep(.15f,foot));
            float3 facet = normalize(cross(dfdx(p),dfdy(p)));
            facet *= dot(facet,view) < 0.f ? -1.f : 1.f;
            n = normalize(mix(n,facet,.65f));
            base = mix(float3(.062f,.060f,.057f),float3(.185f,.172f,.155f),saturate(broad*1.2f-.2f+.25f*in.tint))*(.55f+.85f*grit);
            base = mix(base,float3(.085f,.088f,.045f),smoothstep(.55f,.9f,n.y)*smoothstep(.48f,.62f,broad)*.7f);
            n = bump(n,p,.22f*broad+.035f*grit);
            direct = saturate(dot(n,SUN))*in.light;
            open = .35f+.60f*in.light;
        }
        float3 ambient = mix(float3(.13f,.125f,.105f),float3(.30f,.38f,.50f),n.y*.5f+.5f);
        color = base*(WARM*5.0f*direct+ambient*1.15f*open)+shine;
        color = haze(color,eye,p);
    }
    color *= 1.05f;
    color = saturate((color*(2.51f*color+.03f))/(color*(2.43f*color+.59f)+.14f));
    color = pow(color,float3(1.f/2.2f));
    color = mix(float3(dot(color,float3(.2126f,.7152f,.0722f))),color,.94f);
    color += (hash21(in.clip.xy)-.5f)/255.f;
    return float4(color,1.f);
}
