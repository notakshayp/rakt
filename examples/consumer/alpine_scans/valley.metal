// The host prepends one #define: PASS_LAND, PASS_NEAR, PASS_SCAN, PASS_CAST, PASS_WATER,
// PASS_RIDGE, PASS_SKY, PASS_RESOLVE or one from forest.metal. Every pass uses the kit's two function names.
#include <metal_stdlib>
using namespace metal;

struct Frame {
    float4 eye, side, up, forward;      // w: seconds, focal, width, near
    float4 key, color, sun, moon;       // w: exposure, stars, hour, mirrored
    float4 zenith, horizon, glow;       // w: height, lamp, local effects
    float4 castSide, castUp, castDir;   // w: minus the shadow centre
    float4 motion;                     // horizontal velocity, port and starboard
    float4 quality;                    // x: projected detail multiplier
};

constant float EDGE = 1280.f, CAST = 340.f, CAST_DEPTH = 700.f;
constexpr sampler wrap(filter::linear,mip_filter::linear,address::repeat,max_anisotropy(4));
constexpr sampler hold(filter::linear,address::clamp_to_edge);
constexpr sampler shadowTap(filter::linear,address::clamp_to_edge,compare_func::less_equal);

float4 project(float3 p, constant Frame &f) {
    float3 q = p-f.eye.xyz;
    return float4(dot(q,f.side.xyz)*f.side.w/160.f,dot(q,f.up.xyz)*f.side.w/90.f,f.forward.w,dot(q,f.forward.xyz));
}

float hash21(float2 p) {
    float3 a = fract(p.xyx*float3(.1031f,.1030f,.0973f));
    a += dot(a,a.yzx+33.33f);
    return fract((a.x+a.y)*a.z);
}

float noise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f*f*(3.f-2.f*f);
    return mix(mix(hash21(i),hash21(i+float2(1,0)),f.x),mix(hash21(i+float2(0,1)),hash21(i+float2(1,1)),f.x),f.y);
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

// Breaks up the five-metre mesh edge where terrain, stones and water meet.
float shoreNoise(float2 p) { return .55f*(noise(p*.35f)-.5f)+.30f*(noise(p*1.3f)-.5f); }

float grey(float3 c) { return dot(c,float3(.2126f,.7152f,.0722f)); }

// ---------------------------------------------------------------- atmosphere

float3 heaven(float3 d, constant Frame &f) {
    float h = max(d.y,0.f);
    float toward = saturate(dot(normalize(d.xz+1e-4f),normalize(f.sun.xz))*.5f+.5f);
    float3 color = mix(f.horizon.xyz,f.zenith.xyz,1.f-exp(-4.6f*h));
    color += f.glow.xyz*exp(-6.5f*h)*(.10f+.90f*pow(toward,5.f));
    float s = saturate(dot(d,f.sun.xyz));
    float up = smoothstep(-.06f,.05f,f.sun.y);
    float3 beam = f.color.xyz*step(-.02f,f.sun.y);
    color += beam*(.018f*pow(s,10.f)+.05f*pow(s,140.f)+7.f*up*smoothstep(.99985f,.99993f,s));
    return color;
}

float3 firmament(float3 d, float3 color, constant Frame &f) {
    float stars = f.color.w*smoothstep(.0f,.25f,d.y);
    if (stars > 0.f) {
        float2 p = d.xz/(1.f+d.y)*330.f;
        float2 cell = floor(p);
        float k = hash21(cell);
        float r = length(fract(p)-.5f-.3f*(float2(hash21(cell+3.f),hash21(cell+7.f))-.5f));
        color += stars*step(.90f,k)*pow(hash21(cell+11.f),6.f)*.50f*exp(-r*r*70.f)*mix(float3(1.f,.8f,.62f),float3(.7f,.84f,1.f),hash21(cell+5.f));
        float band = exp(-pow(dot(d,normalize(float3(.62f,.35f,-.70f)))*4.2f,2.f));
        color += stars*band*float3(.010f,.011f,.016f)*smoothstep(.25f,.8f,fbm(p*.05f,5));
    }
    float m = dot(d,f.moon.xyz);
    if (m > .99f) {
        float r = acos(min(m,1.f))/.013f;
        float3 face = float3(.85f,.88f,.95f)*(.55f+.45f*fbm((d.xy-f.moon.xy)*230.f,4))*1.5f;
        color += f.color.w*(face*(1.f-smoothstep(.93f,1.f,r))+.030f*exp(-r*.55f));
    }
    return color;
}

float3 clouds(float3 d, float3 color, constant Frame &f) {
    if (d.y < .012f) return color;
    float2 p = d.xz/(d.y+.10f)*1.30f+float2(f.sun.w*.42f,f.sun.w*.06f);
    p += .38f*(float2(fbm(p*1.6f,4),fbm(p*1.6f+9.f,4))-.5f);
    float body = fbm(p*float2(1.f,1.6f)+4.f,7);
    float thick = smoothstep(.49f,.80f,body);
    float lit = saturate(.40f+2.6f*(body-fbm((p+f.key.xz*.14f)*float2(1.f,1.6f)+4.f,5)));
    float s = saturate(dot(d,f.key.xyz));
    float3 shade = mix(f.horizon.xyz,f.zenith.xyz,.45f)*1.05f;
    float3 bright = f.color.xyz*(.115f+.16f*pow(s,8.f))+shade*.9f+f.glow.xyz*.30f*pow(saturate(dot(d,f.sun.xyz)),3.f);
    return mix(color,mix(shade,bright,lit),thick*.86f*smoothstep(.012f,.20f,d.y)*(1.f-.80f*smoothstep(.34f,.62f,d.y)));
}

// Aerial perspective. Denser in the valley, tinted by the current sky.
float3 haze(float3 color, float3 p, constant Frame &f) {
    float3 ray = p-f.eye.xyz;
    float far = length(ray);
    float3 d = ray/max(far,.001f);
    float drop = d.y*far/340.f;
    float column = abs(drop) < .001f ? 1.f : (1.f-exp(-drop))/drop;
    float amount = far*(.00005f+.00016f*exp(-max(abs(f.eye.y),0.f)/340.f)*column);
    float3 through = exp(-amount*float3(.72f,1.f,1.40f));
    float s = saturate(dot(d,f.sun.xyz)*.5f+.5f);
    float3 air = mix(f.horizon.xyz,f.zenith.xyz,.42f)*.80f+f.glow.xyz*.36f*pow(s,4.f)+f.color.xyz*.030f*pow(s,8.f);
    if (f.horizon.w > 0.f && f.moon.w <= 0.f) {
        // Night air catches a little of the beam.
        float spot = smoothstep(.80f,.985f,dot(d,normalize(f.forward.xyz-float3(0.f,.07f,0.f))));
        air += f.horizon.w*spot*.010f;
        color += f.horizon.w*spot*.0016f*(1.f-exp(-far*.05f));
    }
    return color*through+air*(1.f-through);
}

float3 ambient(float3 n, constant Frame &f) {
    float3 sky = mix(f.horizon.xyz,f.zenith.xyz,.66f)*1.45f+f.glow.xyz*.05f;
    float3 ground = f.color.xyz*max(f.key.y,0.f)*float3(.040f,.040f,.026f)+sky*.18f;
    return mix(ground,sky,n.y*.5f+.5f);
}

float3 aircraft(constant Frame &f) {
    return float3(f.eye.x,f.moon.w > 0.f ? -f.eye.y : f.eye.y,f.eye.z);
}

// The drone carries a headlight and alternating navigation lights. The
// lamp sits at the eye, so its own shadows are always hidden from view.
float3 headlight(float3 p, float3 n, float wrapping, constant Frame &f) {
    float on = f.horizon.w;
    if (on <= .001f) return 0.f;
    float flip = f.moon.w > 0.f ? -1.f : 1.f;
    float3 e = aircraft(f), dir = f.forward.xyz*float3(1.f,flip,1.f);
    float3 wing = f.side.xyz*float3(1.f,flip,1.f);
    float3 v = p-e;
    float d = length(v);
    if (d >= 48.f) return 0.f;
    float3 l = v/max(d,1e-4f);
    float face = saturate((dot(n,-l)+wrapping)/(1.f+wrapping));
    float spot = smoothstep(.79f,.965f,dot(l,normalize(dir-float3(0.f,.07f,0.f))));
    float3 light = float3(1.f,.95f,.86f)*(.72f*spot+.035f)*face/(1.f+d*d*.0045f);
    float near = face*(1.f-smoothstep(5.f,15.f,d))/(1.f+d*d*.040f);
    float lean = dot(l,wing);
    light += near*(float3(1.f,.036f,.013f)*f.motion.z*saturate(.35f-lean)
                  +float3(.018f,1.f,.14f)*f.motion.w*saturate(.35f+lean))*.94f;
    return light*on*(1.f-smoothstep(32.f,48.f,d));
}

float3 bump(float3 n, float3 p, float h) {
    float3 px = dfdx(p), py = dfdy(p);
    float3 a = cross(py,n), b = cross(n,px);
    float det = dot(px,a);
    float3 grad = sign(det)*(dfdx(h)*a+dfdy(h)*b);
    return normalize(max(abs(det),1e-7f)*n-grad);
}

float4 develop(float3 color, constant Frame &f, float2 pixel) {
    // The mirror keeps linear light. Two bits of headroom are enough here.
    if (f.moon.w > 0.f) return float4(sqrt(saturate(color*.25f)),1.f);
    color *= f.key.w;
    float2 q = pixel/float2(f.up.w,f.zenith.w)-.5f;
    color *= 1.f-.42f*dot(q,q);
    color = mix(color,grey(color)*float3(.78f,.94f,1.22f),.62f*f.color.w);
    color = saturate((color*(2.51f*color+.03f))/(color*(2.43f*color+.59f)+.14f));
    color = pow(color,float3(1.f/2.2f));
    return float4(color+(hash21(pixel)-.5f)/255.f,1.f);
}

// ---------------------------------------------------------------- shadows

float heightAt(texture2d<float> tall, float2 p) {
    float2 g = clamp((p+6400.f)/12.5f,0.f,1022.99f);
    uint2 i = uint2(g);
    float2 u = fract(g);
    return mix(mix(tall.read(i).x,tall.read(i+uint2(1,0)).x,u.x),mix(tall.read(i+uint2(0,1)).x,tall.read(i+uint2(1,1)).x,u.x),u.y);
}

// One lookup replaces a march per vertex. PASS_RIDGE refreshes the map.
float ridgeAt(texture2d<float> ridge, float2 p) { return ridge.sample(hold,(p+6400.f)/12800.f,level(0.f)).x; }

// Mountains shade the valley from any sun angle.
float ridgeLight(texture2d<float> tall, float3 p, constant Frame &f) {
    float open = 1.f, t = 26.f;
    for (int i=0; i<22; ++i) {
        float3 q = p+f.key.xyz*t;
        open = min(open,.5f+(q.y+2.f-heightAt(tall,q.xz))/(t*.055f+2.f));
        if (open <= 0.f || q.y > 1900.f) break;
        t *= 1.27f;
    }
    return saturate(open);
}

float4 castPosition(float3 p, constant Frame &f) {
    float3 q = float3(dot(p,f.castSide.xyz)+f.castSide.w,dot(p,f.castUp.xyz)+f.castUp.w,dot(p,f.castDir.xyz)+f.castDir.w);
    return float4(q.xy/CAST,.5f+.5f*q.z/CAST_DEPTH,1.f);
}

float crownLight(depth2d<float> cast, float3 p, float bias, constant Frame &f, float2 pixel) {
    float3 q = castPosition(p,f).xyz;
    float rim = smoothstep(1.f,.88f,max(abs(q.x),abs(q.y)));
    if (rim <= 0.f) return 1.f;
    float2 uv = float2(q.x,-q.y)*.5f+.5f;
    float turn = 6.2831853f*hash21(pixel), sum = 0.f;
    float2 a = float2(cos(turn),sin(turn));
    // The map stores the depth nearest the light, so lit points compare greater.
    for (int i=0; i<8; ++i) {
        float r = sqrt((float(i)+.5f)/8.f)*.00095f;
        float t = float(i)*2.39996f;
        float2 o = float2(cos(t),sin(t))*r;
        sum += 1.f-cast.sample_compare(shadowTap,uv+float2(o.x*a.x-o.y*a.y,o.x*a.y+o.y*a.x),q.z+bias/CAST_DEPTH);
    }
    return mix(1.f,sum/8.f,rim);
}

// ---------------------------------------------------------------- ground
// The host defines RING_CELL, RING_CELLS, RING_LEVELS and NODE_LOD so that
// engine/ground_rings.blood and this file cannot drift apart.

// One texture holds the survey, the relief tiles with their mips, and the
// five-metre mesh. relief_atlas in stage.blood lays it out.
float bedAt(texture2d<float> bed, float2 p) {
    float2 g = clamp((p+EDGE)/5.f,0.f,511.99f);
    uint2 i = uint2(g);
    float2 u = fract(g);
    return mix(mix(bed.read(i).x,bed.read(i+uint2(1,0)).x,u.x),mix(bed.read(i+uint2(0,1)).x,bed.read(i+uint2(1,1)).x,u.x),u.y);
}

// Catmull-Rom removes the creases that bilinear samples leave every 5 m.
float smoothBed(texture2d<float> bed, float2 p) {
    float2 g = clamp((p+EDGE)/5.f,1.f,509.99f);
    int2 i = int2(g);
    float2 u = fract(g);
    float4 x = float4(((-.5f*u.x+1.f)*u.x-.5f)*u.x,(1.5f*u.x-2.5f)*u.x*u.x+1.f,((-1.5f*u.x+2.f)*u.x+.5f)*u.x,(.5f*u.x-.5f)*u.x*u.x);
    float4 y = float4(((-.5f*u.y+1.f)*u.y-.5f)*u.y,(1.5f*u.y-2.5f)*u.y*u.y+1.f,((-1.5f*u.y+2.f)*u.y+.5f)*u.y,(.5f*u.y-.5f)*u.y*u.y);
    float sum = 0.f;
    for (int b=0; b<4; ++b) for (int a=0; a<4; ++a) sum += x[a]*y[b]*bed.read(uint2(i+int2(a-1,b-1))).x;
    return sum;
}

float2 reliefLevel(texture2d<float> bed, float2 p, uint level) {
    constexpr uint2 home[5] = {uint2(0,520),uint2(520,0),uint2(1036,0),uint2(1296,0),uint2(1428,0)};
    constexpr uint2 pair[5] = {uint2(1024,0),uint2(1016,0),uint2(0,256),uint2(0,128),uint2(0,64)};
    float2 g = p/(.4f*float(1u<<level));
    uint wrapAt = (1024u>>level)-1u;
    float2 low = floor(g), u = g-low;
    uint2 i = uint2(int2(low))&wrapAt, k = (i+1u)&wrapAt;
    float2 sum = 0.f;
    for (uint c=0; c<2u; ++c) {
        uint2 o = home[level]+pair[level]*c;
        sum[c] = mix(mix(bed.read(o+i).x,bed.read(o+uint2(k.x,i.y)).x,u.x),mix(bed.read(o+uint2(i.x,k.y)).x,bed.read(o+k).x,u.x),u.y);
    }
    return sum;
}

// Relief to add where the survey reads base. x: knolls, y: ruts.
float bumpsAt(texture2d<float> bed, float2 p, float base, float lod) {
    float2 a = abs(p);
    float inside = 1.f-smoothstep(EDGE-90.f,EDGE-20.f,max(a.x,a.y));
    if (inside <= 0.f) return 0.f;
    uint low = uint(clamp(lod,0.f,4.f));
    float f = clamp(lod,0.f,4.f)-float(low);
    float2 h = reliefLevel(bed,p,low);
    if (f > 0.f) h = mix(h,reliefLevel(bed,p,low+1u),f);
    float dry = smoothstep(.2f,3.f,base);
    return inside*(h.x*dry+h.y*(.16f+.28f*dry));
}

float groundLod(texture2d<float> bed, float2 p, float lod) {
    float base = smoothBed(bed,p);
    return base+bumpsAt(bed,p,base,lod);
}

// The ground is a function of the world alone. Frame stays in the signature
// for its callers, and nothing about the camera is read from it.
float groundAt(texture2d<float> bed, float2 p, constant Frame &) { return groundLod(bed,p,0.f); }

// The five-metre triangles that take over past the last ring.
float meshAt(texture2d<float> bed, float2 p) {
    float2 g = clamp((p+EDGE)/5.f,0.f,511.99f);
    uint2 i = uint2(g)+uint2(0,1544);
    float2 u = fract(g);
    float b = bed.read(i+uint2(1,0)).x, c = bed.read(i+uint2(0,1)).x;
    if (u.x+u.y < 1.f) { float a = bed.read(i).x; return a+(b-a)*u.x+(c-a)*u.y; }
    float d = bed.read(i+uint2(1,1)).x;
    return d+(c-d)*(1.f-u.x)+(b-d)*(1.f-u.y);
}

float2 ringCentre(constant Frame &f) {
    float step = RING_CELL*float(1u<<RING_LEVELS);
    return floor(f.eye.xz/step+.5f)*step;
}

// ---------------------------------------------------------------- terrain
#if defined(PASS_LAND) || defined(PASS_NEAR) || defined(PASS_WATER)

// Planar coordinates with their screen derivatives. Explicit gradients keep
// mip choice correct inside branches that skip absent materials.
struct Plane { float2 p, x, y; };

float3 tile(texture2d_array<float> t, Plane q, float metres, uint layer) {
    return t.sample(wrap,q.p/metres,layer,gradient2d(q.x/metres,q.y/metres)).rgb;
}

// Two rotated scales hide the repeat of a square scan. One is enough where
// the blend weight is settled.
float3 scatter(texture2d_array<float> t, Plane q, float metres, uint layer, float pick) {
    float k = smoothstep(.38f,.62f,pick);
    float3 c = 0.f;
    if (k < .98f) c += (k > .02f ? 1.f-k : 1.f)*tile(t,q,metres,layer);
    if (k > .02f) {
        float2x2 turn = float2x2(float2(.83f,-.56f),float2(.56f,.83f));
        Plane o = {turn*q.p+metres*.64f,turn*q.x,turn*q.y};
        c += (k < .98f ? k : 1.f)*tile(t,o,metres*1.73f,layer);
    }
    return c;
}

float2 tangent(texture2d_array<float> t, Plane q, float metres, uint layer) { return tile(t,q,metres,layer).xy*2.f-1.f; }

// Forest floor from three ground scans. Broad noise picks the ground, and each
// scan's own height decides where one breaks through another.
float3 soil(texture2d_array<float> scan, texture2d_array<float> relief, Plane q, float3 turf, thread float2 &lean) {
    Plane s = {float2(.89f*q.p.x+.46f*q.p.y,.89f*q.p.y-.46f*q.p.x),float2(.89f*q.x.x+.46f*q.x.y,.89f*q.x.y-.46f*q.x.x),float2(.89f*q.y.x+.46f*q.y.y,.89f*q.y.y-.46f*q.y.x)};
    float4 dirt = scan.sample(wrap,q.p/3.15f,6u,gradient2d(q.x/3.15f,q.y/3.15f));
    float4 weed = scan.sample(wrap,s.p/2.1f,7u,gradient2d(s.x/2.1f,s.y/2.1f));
    float broad = fbm(q.p*.16f+5.f,4), mid = fbm(q.p*.73f+2.f,3);
    // The weeds grew on red clay. Turn the clay brown and keep the leaves.
    float clay = saturate((weed.r-weed.g)*9.f);
    float3 green = mix(weed.rgb*float3(.80f,.86f,.70f),grey(weed.rgb)*float3(1.12f,.98f,.78f),clay);
    float3 needles = mix(float3(grey(turf)),turf,.40f)*float3(.66f,.60f,.50f);
    float growth = smoothstep(.40f,.58f,broad+.30f*(mid-.45f)+.22f*(weed.a-dirt.a));
    float stony = smoothstep(.44f,.60f,mid+.35f*(dirt.a-.5f));
    float3 c = mix(needles,dirt.rgb*float3(.92f,.86f,.76f),stony);
    c = mix(c,green,growth*.92f);
    lean = mix(mix(tangent(relief,q,2.6f,3),tangent(relief,q,3.15f,6),stony),tangent(relief,s,2.1f,7),growth);
    float hollow = mix(mix(.75f,dirt.a,stony),weed.a,growth);
    return c*float3(.60f,.555f,.47f)*(.40f+.95f*hollow)*(.62f+.72f*mid);
}

float3 pebbleSample(texture2d_array<float> scan, Plane q, bool normal) {
    float2 uv = q.p/2.4f, dx = q.x/2.4f, dy = q.y/2.4f;
    // Strong minification already removes all identifiable stones. Cross
    // fade to a single filtered tap, including through the water surface.
    float k = smoothstep(.09f,.22f,min(length(dx),length(dy)));
    float3 c = 0.f;
    if (k < 1.f) {
        auto chart = rakt::tile_chart(uv*1.35f);
        c = rakt::sample_surface(scan,wrap,5u,uv,dx,dy,chart,normal);
    }
    if (k > 0.f) {
        float3 simple = normal ? float3(0.f,0.f,1.f) : tile(scan,q,2.4f,5u);
        c = mix(c,simple,k);
    }
    return c;
}

float3 pebbles(texture2d_array<float> scan, Plane q) {
    float3 c = pebbleSample(scan,q,false);
    float drift = noise(q.p*.18f+31.f);
    float3 tint = mix(float3(.84f,.88f,.90f),float3(1.14f,1.05f,.90f),drift);
    return mix(float3(grey(c)),c,.72f)*.72f*tint;
}
#endif

#if defined(PASS_LAND) || defined(PASS_NEAR)
struct Face {
    float4 clip [[position]];
    float3 point;
    float3 normal;
    float open;
    float ridge;
};

#if defined(PASS_NEAR)
vertex Face drawWorld(uint id [[vertex_id]], constant Frame &f [[buffer(1)]],
                      texture2d<float> ridge [[texture(0)]], texture2d<float> bed [[texture(1)]],
                      texture2d<float> shelter [[texture(2)]]) {
    // ring_vertex in engine/ground_rings.blood is the tested twin of this.
    constexpr uint row = RING_CELLS+1u;
    uint ring = id/(row*row), k = id%(row*row);
    uint2 at = uint2(k%row,k/row);
    float cell = RING_CELL*float(1u<<ring), half1 = cell*float(RING_CELLS)*.5f;
    float2 q = ringCentre(f)+(float2(at)-float(RING_CELLS/2u))*cell;
    float2 away = abs(q-f.eye.xz);
    float end = half1-.5f*RING_CELL*float(1u<<RING_LEVELS)-cell;
    float morph = smoothstep(half1*.55f,end,max(away.x,away.y));
    float lod = float(ring), finish = 0.f;
    if (ring+1u == RING_LEVELS) finish = morph;
    else { q -= float2(at&1u)*cell*morph; lod += morph; }
    float h = groundLod(bed,q,lod);
    // Normals use one fixed step in the world, so light stays put as well.
    float e = .5f, soft = max(lod-1.f,0.f);
    float3 n = normalize(float3(groundLod(bed,q-float2(e,0),soft)-groundLod(bed,q+float2(e,0),soft),2.f*e,
                                groundLod(bed,q-float2(0,e),soft)-groundLod(bed,q+float2(0,e),soft)));
    if (finish > 0.f) {
        h = mix(h,meshAt(bed,q),finish);
        float3 far = normalize(float3(meshAt(bed,q-float2(5,0))-meshAt(bed,q+float2(5,0)),10.f,meshAt(bed,q-float2(0,5))-meshAt(bed,q+float2(0,5))));
        n = normalize(mix(n,far,finish));
    }
    float3 p = float3(q.x,h,q.y);
    float open = shelter.sample(hold,((q+EDGE)/5.f+.5f)/513.f,level(0.f)).x;
    return {project(p,f),p,n,open,ridgeAt(ridge,q)};
}
#else
vertex Face drawWorld(uint id [[vertex_id]], device const uint4 *vertices [[buffer(0)]],
                      constant Frame &f [[buffer(1)]], texture2d<float> ridge [[texture(0)]]) {
    uint4 entry = vertices[id];
    float3 p = as_type<float3>(entry.xyz);
    float2 o = (float2((entry.w>>16)&255u,(entry.w>>8)&255u)-128.f)/127.f;
    float3 n = float3(o.x,1.f-abs(o.x)-abs(o.y),o.y);
    if (n.y < 0.f) n.xz = (1.f-abs(n.zx))*select(float2(-1.f),float2(1.f),n.xz >= 0.f);
    // Sink the five-metre mesh below the rings that replace it. The rings have
    // already taken its shape where the two overlap.
    float2 around = abs(p.xz-ringCentre(f));
    float reach = RING_CELL*float(1u<<(RING_LEVELS-1u))*float(RING_CELLS)*.5f;
    if (f.moon.w <= 0.f && max(around.x,around.y) < reach-9.f) p.y -= 30.f;
    return {project(p,f),p,normalize(n),float(entry.w&255u)/255.f,ridgeAt(ridge,p.xz)};
}
#endif

fragment float4 recordSurface(Face in [[stage_in]], constant Frame &f [[buffer(1)]],
        texture2d_array<float> scan [[texture(0)]], texture2d_array<float> relief [[texture(1)]],
        texture2d<float> slopes [[texture(2)]], depth2d<float> cast [[texture(3)]]) {
    float3 p = in.point;
    if (f.moon.w > 0.f && p.y < -.8f) discard_fragment();
    float far = length(p-f.eye.xyz);
    float3 n = normalize(in.normal);
    // Normals from the height field show gullies finer than any mesh tier.
    float2 st = (p.xz+6400.f)/12800.f;
    float3 fine = normalize(slopes.sample(hold,st).xyz*2.f-1.f);
    float outside = smoothstep(EDGE-60.f,EDGE+10.f,max(abs(p.x),abs(p.z)));
    n = normalize(mix(n,fine,max(outside,.35f)));
    float3 flat = n;

    float3 px = dfdx(p), py = dfdy(p);
    Plane flatland = {p.xz,px.xz,py.xz};
    bool glass = f.moon.w > 0.f;
    float broad = fbm(p.xz*.0085f,3), patchy = fbm(p.xz*.045f+7.f,4), pick = noise(p.xz*.071f+3.f);
    float steep = 1.f-n.y;
    float near = glass ? 0.f : exp(-far*.010f), mid = glass ? 0.f : exp(-far*.0016f);

    float y = p.y+.35f*shoreNoise(p.xz);
    float beach = smoothstep(2.9f,1.3f,y+1.6f*(patchy-.5f));
    // Repeats of the 34 m rock would show as a grid far away. Fade them.
    float middle = exp(-far*.00075f);
    float lift = mix(.5f,grey(tile(scan,flatland,34.f,2))*4.f-.5f,middle);
    float bare = smoothstep(.24f,.42f,steep+.34f*(patchy-.5f)+.14f*(lift-.5f));
    bare = max(bare,smoothstep(360.f,560.f,p.y+260.f*(broad-.5f)+240.f*(patchy-.5f)+60.f*(lift-.5f)));
    float crumbs = smoothstep(.60f,.72f,patchy+.18f*(lift-.5f));
    float litter = smoothstep(.92f,.45f,in.open);
    float rocky = max(bare,crumbs*.8f*(1.f-litter));
    float snow = smoothstep(400.f,610.f,p.y+250.f*(broad-.5f)+150.f*(lift-.5f))*smoothstep(.47f,.30f,steep+.26f*(patchy-.5f)+.15f*(lift-.5f));

    float3 base = 0.f;
    if (rocky < .99f && beach < .99f && snow < .99f) {
        // Meadow: aerial scans for colour, a ground scan for close texture.
        float3 field = scatter(scan,flatland,62.f,0,pick);
        float blend = smoothstep(.36f,.62f,patchy)*.60f;
        float3 meadow = field*1.45f;
        if (blend > .02f) meadow = mix(meadow,scatter(scan,flatland,19.f,1,pick)*.72f,blend);
        meadow = mix(float3(grey(meadow)),meadow,.62f)*float3(.74f,.80f,.58f);
        meadow = mix(meadow,float3(grey(meadow))*float3(1.35f,1.12f,.70f),.50f*smoothstep(.42f,.66f,broad));
        float3 turf = float3(.150f,.135f,.075f);
        if (near > .03f) {
            turf = scatter(scan,flatland,2.6f,3,noise(p.xz*.31f));
            float3 grain = turf/.135f;
            meadow *= mix(float3(1.f),mix(float3(grey(grain)),grain,.45f),near*.85f);
            float2 blades = tangent(relief,flatland,2.6f,3);
            n = normalize(n+float3(blades.x,0.f,-blades.y)*(1.f-bare)*near*.75f);
        }
        float2 lean = 0.f;
        bool rich = !glass && far < 420.f;
        float3 ground = rich ? soil(scan,relief,flatland,turf,lean) : meadow*float3(.80f,.72f,.60f);
        // Forest floor under crowns. In the open it shows through worn turf.
        float worn = smoothstep(.50f,.68f,fbm(p.xz*.21f+11.f,4)+.10f*(lift-.5f));
        float under = max(smoothstep(0.f,.50f,litter),worn*.75f*exp(-far*.004f));
        meadow *= mix(1.f,.62f+.80f*fbm(p.xz*.62f+4.f,3),exp(-far*.006f));
        base = mix(meadow,ground,under);
        n = normalize(n+float3(lean.x,0.f,-lean.y)*under*1.15f*(1.f-bare));
        if (!glass) {
            float2 knolls = tangent(relief,flatland,62.f,0);
            n = normalize(n+float3(knolls.x,0.f,-knolls.y)*(1.f-bare)*.55f);
        }
    }
    if (rocky > .01f && beach < .99f) {
        // The same rock at three scales, projected along each facing axis.
        float3 w = max(pow(abs(flat),4.f)-.02f,0.f);
        w /= w.x+w.y+w.z;
        Plane sides[3] = {{-p.zy,-px.zy,-py.zy},flatland,{-p.xy,-px.xy,-py.xy}};
        float3 stone = 0.f, pushed = 0.f;
        float whole = 0.f;
        for (int i=0; i<3; ++i) {
            float size = i == 0 ? 6.f : i == 1 ? 34.f : 210.f;
            float part = i == 0 ? .30f*mid : i == 1 ? .38f*middle : .42f;
            if (part < .02f) continue;
            whole += part;
            float k = i == 0 ? .8f*mid : i == 1 ? 1.1f*middle : 1.25f;
            for (int a=0; a<3; ++a) {
                if (w[a] <= .01f) continue;
                stone += part*w[a]*tile(scan,sides[a],size,2);
                if (glass) continue;
                float2 g = k*w[a]*tangent(relief,sides[a],size,2);
                pushed += a == 0 ? float3(0.f,g.y,-g.x) : a == 1 ? float3(g.x,0.f,-g.y) : float3(-g.x,g.y,0.f);
            }
        }
        // The scan is ochre. Keep its structure and shift it to alpine granite.
        stone /= whole;
        stone = mix(float3(grey(stone)),stone,.20f)*float3(.98f,1.f,1.05f);
        stone = pow(max(stone*5.2f,0.f),float3(1.55f))*.155f;
        stone *= .72f+.56f*fbm(float2(p.y*.032f+broad*3.f,dot(p.xz,float2(.004f))),3);
        base = mix(base,stone*1.05f,rocky);
        n = normalize(n+pushed*max(bare,crumbs*.5f)*.62f);
    }
    // Shore: dry pebbles, then a dark wet band that matches the water's bed.
    float wet = 0.f;
    if (beach > .01f) {
        base = mix(base,pebbles(scan,flatland),beach);
        if (!glass) {
            float2 stones = pebbleSample(relief,flatland,true).xy;
            n = normalize(mix(n,normalize(flat+float3(stones.x,0.f,stones.y)*.8f*mid),beach));
        }
        wet = smoothstep(.34f+.16f*noise(p.xz*1.1f),.04f,p.y);
        base *= 1.f-.55f*wet;
    }
    if (snow > .01f) {
        base = mix(base,.30f+.62f*tile(scan,flatland,9.f,4),snow);
        float2 drift = glass ? float2(0.f) : tangent(relief,flatland,9.f,4);
        n = normalize(mix(n,normalize(flat+float3(drift.x,0.f,-drift.y)*.35f),snow*.72f));
    }

    float direct = saturate(dot(n,f.key.xyz))*smoothstep(-.10f,.12f,dot(flat,f.key.xyz));
    direct *= in.ridge*crownLight(cast,p+flat*.35f,.7f,f,in.clip.xy);
    float open = .42f+.58f*in.open;
    float3 color = base*(f.color.xyz*direct*.62f+ambient(n,f)*open);
    color += base*headlight(p,n,.15f,f);
    float3 h = normalize(normalize(f.eye.xyz-p)+f.key.xyz);
    color += f.color.xyz*direct*(wet*.10f*pow(saturate(dot(n,h)),70.f)+snow*.05f*pow(saturate(dot(n,h)),24.f));
    return develop(haze(color,p,f),f,in.clip.xy);
}
#endif

// ---------------------------------------------------------------- scans
struct Item { packed_float3 place; float scale, yaw, stretch, tint, open; float4 sphere, bands; };
struct Point3 { packed_float3 place; uint word; uint normal; packed_float2 uv; uint spare; };

// Complementary thresholds: a pixel shows the old mesh or the new, never both.
bool dissolved(float fade, float2 pixel) {
    if (fade == 0.f) return false;
    float k = fract(52.9829189f*fract(dot(floor(pixel),float2(.06711056f,.00583715f))));
    return fade > 0.f ? k > fade : k <= -fade;
}

// detail_mix from engine/detail.blood, evaluated for this frame's camera. The
// list says which of a pair this is. Size alone says how much of it to show.
float meshFade(uint word, Item it, constant Frame &f) {
    if ((word&0x40000000u) == 0u) return 0.f;
    float size = f.quality.x*f.side.w*f.zenith.w/90.f*it.sphere.w/max(length(it.sphere.xyz-f.eye.xyz),it.sphere.w);
    float2 band = word&0x20000000u ? it.bands.zw : it.bands.xy;
    float w = smoothstep(band.x,band.y,size);
    return word&0x80000000u ? -w : max(w,.0001f);
}

// Keep the same share of texels at every mip so distant crowns stay full.
float coverage(texture2d_array<float> skin, float2 uv, thread float4 &c) {
    c = skin.sample(wrap,uv,0u);
    float level = max(0.f,skin.calculate_clamped_lod(wrap,uv));
    return c.a*(1.f+.42f*level);
}

#if defined(PASS_SCAN) || defined(PASS_CAST)
struct Leaf {
    float4 clip [[position]];
    float3 point;
    float3 normal;
    float2 uv;
    float open;
    float ridge;
    float tint [[flat]];
    float lift;
    uint material [[flat]];
    float fade [[flat]];
};

vertex Leaf drawWorld(uint id [[vertex_id]], uint slot [[instance_id]],
        device const Point3 *mesh [[buffer(0)]], constant Frame &f [[buffer(1)]],
        device const Item *items [[buffer(2)]], device const uint *ids [[buffer(3)]],
        texture2d<float> ridge [[texture(0)]], texture2d<float> bed [[texture(1)]]) {
    uint word = ids[slot];
    Item it = items[word&0xfffffu];
    Point3 v = mesh[id];
    uint material = v.word>>24;
    float3 q = float3(v.place)*float3(it.scale,it.scale*it.stretch,it.scale);
    float3 n = (float3(v.normal&255u,(v.normal>>8)&255u,(v.normal>>16)&255u)-128.f)/127.f;
    // Grass keeps one wind direction. Only a slight turn varies it.
    float yaw = material == 7u ? (it.yaw-3.14159f)*.16f : it.yaw;
    float c = cos(yaw), s = sin(yaw);
    q = float3(q.x*c+q.z*s,q.y,q.z*c-q.x*s);
    n = float3(n.x*c+n.z*s,n.y,n.z*c-n.x*s);
    float3 base = float3(it.place);
    bool leafy = material == 0u || material == 5u || material == 7u;
    if (material < 2u || leafy) {
        float sway = sin(f.eye.w*1.1f+base.x*.05f+base.z*.04f)+.4f*sin(f.eye.w*2.7f+base.x*.3f);
        q.xz += float2(.00016f,.00010f)*q.y*q.y*sway;
        if (material == 7u) q.xz += .035f*float(v.word&255u)/255.f*float2(1.f,.7f)*(sin(f.eye.w*1.7f+base.x*.35f+base.z*.3f)+.5f*sin(f.eye.w*3.9f+base.x*1.3f));
        else if (leafy) q.y += .030f*sin(f.eye.w*2.1f+q.x*1.7f+q.z*1.3f+base.x);
    }
    // Everything is planted on the fixed ground already. Grass also follows it
    // from blade to blade.
    if (material == 7u) base.y += groundAt(bed,base.xz+q.xz,f)-groundAt(bed,base.xz,f);
    if (f.glow.w > 0.f && (material == 7u || material == 5u)) {
        float4 flow = rakt::wash(base-aircraft(f),f.motion.xy,8.f,8.f,.24f);
        if (flow.z > 0.f) {
            float tip = material == 7u ? float(v.word&255u)/255.f : smoothstep(.02f,.68f,q.y);
            float flex = tip*min(max(q.y,0.f),.48f)*(.48f+.08f*sin(f.eye.w*14.f+base.x*3.f+base.z));
            q.xz += flow.xy*flex;
            q.y -= flow.z*flex*.31f;
        }
    }
    float3 p = base+q;
    Leaf out;
#if defined(PASS_CAST)
    out.clip = castPosition(p,f);
    out.ridge = 1.f;
#else
    out.clip = project(p,f);
    out.ridge = ridgeAt(ridge,base.xz);
#endif
    out.point = p;
    out.normal = n;
    out.uv = float2(v.uv);
    out.open = float(v.word&255u)/255.f*(material < 2u || material == 0u || material == 5u ? it.open*.4f+.6f : 1.f);
    out.tint = it.tint;
    out.lift = q.y;
    out.material = material;
    out.fade = meshFade(word,it,f);
    return out;
}

#if defined(PASS_CAST)
fragment float4 recordSurface(Leaf in [[stage_in]], texture2d_array<float> skin [[texture(0)]]) {
    float4 c;
    if (in.material == 0u && coverage(skin,in.uv,c) < .45f) discard_fragment();
    return float4(1.f);
}
#else
fragment float4 recordSurface(Leaf in [[stage_in]], constant Frame &f [[buffer(1)]],
        texture2d_array<float> skin [[texture(0)]], texture2d_array<float> bumps [[texture(1)]],
        texture2d_array<float> scan [[texture(2)]], depth2d<float> cast [[texture(3)]],
        texture2d_array<float> relief [[texture(4)]]) {
    float3 p = in.point;
    if ((f.moon.w > 0.f && p.y < -.8f) || dissolved(in.fade,in.clip.xy)) discard_fragment();
    float3 view = normalize(f.eye.xyz-p);
    float3 n = normalize(in.normal);
    float3 base, color;
    if (in.material == 0u || in.material == 5u || in.material == 7u) {
        float4 c = float4(.060f,.092f,.034f,1.f)*(.75f+.5f*in.uv.y);
        c.a = 1.f;
        if (in.material == 7u) {
            // Roots carry the soil's own colour, so blades grow out of it.
            float3 root = scan.sample(wrap,p.xz/2.6f,3).rgb*float3(.62f,.66f,.40f);
            float3 blade = mix(float3(.085f,.115f,.030f),float3(.165f,.155f,.060f),noise(p.xz*.33f)*.8f+.4f*noise(p.xz*9.f));
            c.rgb = mix(root,blade,smoothstep(.05f,.75f,in.open))*1.5f;
        }
        if (in.material == 0u && coverage(skin,in.uv,c) < .45f) discard_fragment();
        base = c.rgb/max(c.a,.12f);
        base = min(base,.42f)*.62f;
        base = mix(float3(grey(base)),base,.66f);
        // Individual trees range from blue spruce to dry olive.
        if (in.material == 7u) base *= .88f+.24f*in.tint;
        else base *= mix(float3(.66f,.80f,.82f),float3(1.10f,.98f,.70f),in.tint)*(.78f+.40f*fract(in.tint*7.3f));
        float2 t = in.material == 0u ? bumps.sample(wrap,in.uv,0u).xy*2.f-1.f : float2(0.f);
        n = normalize(n+.55f*(t.x*f.side.xyz+t.y*f.up.xyz));
        float light = in.ridge*crownLight(cast,p+f.key.xyz*.5f,.9f,f,in.clip.xy);
        float front = saturate(dot(n,f.key.xyz)*.62f+.38f);
        float through = .55f*pow(saturate(dot(-view,f.key.xyz)),3.f);
        float inner = in.material == 7u ? .38f+.62f*in.open : in.open*in.open;
        color = base*(f.color.xyz*light*(front*front*(.25f+.75f*inner)+through*in.open)*.95f+ambient(n,f)*(.48f+.80f*inner));
        color += base*headlight(p,n,.8f,f)*(.35f+.65f*inner)*2.3f;
        color += f.color.xyz*light*inner*.012f*pow(saturate(dot(n,normalize(view+f.key.xyz))),12.f);
    } else {
        float2 dx = dfdx(in.uv), dy = dfdy(in.uv);
        float3 px = dfdx(p), py = dfdy(p);
        float rock = step(1.5f,float(in.material));
        base = skin.sample(wrap,in.uv,min(in.material,4u)).rgb;
        base = mix(float3(grey(base)),base,mix(.8f,.45f,rock))*mix(1.5f*in.open,1.f,rock);
        float det = dx.x*dy.y-dy.x*dx.y;
        if (abs(det) > 1e-12f) {
            float3 t = normalize((px*dy.y-py*dx.y)*sign(det)), b = normalize((py*dx.x-px*dy.x)*sign(det));
            float2 k = bumps.sample(wrap,in.uv,min(in.material,4u)).xy*2.f-1.f;
            n = normalize(n+1.1f*rock*step(float(in.material),4.5f)*(t*k.x+b*k.y));
        }
        if (rock > 0.f) {
            base = pow(base,float3(.80f))*(1.05f+.35f*in.tint);
            float wet = smoothstep(.40f,.08f,p.y);
            base *= 1.f-.5f*wet;
        }
        if (in.material == 1u) {
            // Scanned pine bark, one tile per half turn. Its height map offsets
            // the lookup, so plates stand out from the furrows.
            float2 uv = in.uv*float2(1.f,1.76f);
            float2 gx = dfdx(uv), gy = dfdy(uv);
            float turn = gx.x*gy.y-gy.x*gx.y;
            float3 t = float3(1,0,0), b = float3(0,1,0);
            if (abs(turn) > 1e-12f) {
                t = normalize((px*gy.y-py*gx.y)*sign(turn));
                b = normalize((py*gx.x-px*gy.x)*sign(turn));
            }
            float close = exp(-length(f.eye.xyz-p)*.05f);
            for (int i=0; i<3; ++i) {
                float h = scan.sample(wrap,uv,8u,gradient2d(gx,gy)).a-.5f;
                uv += float2(dot(view,t),dot(view,b))/max(dot(view,normalize(in.normal)),.35f)*h*.011f*close;
            }
            float4 bark = scan.sample(wrap,uv,8u,gradient2d(gx,gy));
            float2 k = relief.sample(wrap,uv,8u,gradient2d(gx,gy)).xy*2.f-1.f;
            n = normalize(n+1.5f*(t*k.x+b*k.y));
            base = mix(float3(grey(bark.rgb)),bark.rgb,.55f)*(.30f+1.25f*smoothstep(.15f,.75f,bark.a))*(.60f+.45f*in.open)*.62f;
        }
        float light = in.ridge*crownLight(cast,p+n*.12f,.45f,f,in.clip.xy);
        float open = mix(.80f,.35f+.65f*saturate(in.lift*1.6f+.25f),rock);
        color = base*(f.color.xyz*saturate(dot(n,f.key.xyz))*light*.62f+ambient(n,f)*open+headlight(p,n,.10f,f));
    }
    return develop(haze(color,p,f),f,in.clip.xy);
}
#endif
#endif

// ---------------------------------------------------------------- water
#if defined(PASS_WATER)
struct Sheet { float4 clip [[position]]; float3 point; };

vertex Sheet drawWorld(uint id [[vertex_id]], constant Frame &f [[buffer(1)]]) {
    constexpr float2 corner[6] = {float2(-1,-1),float2(1,-1),float2(-1,1),float2(1,-1),float2(1,1),float2(-1,1)};
    float3 p = float3(corner[id].x*6300.f,0.f,corner[id].y*6300.f);
    return {project(p,f),p};
}

// Six wind waves of falling length. Each fades before it can alias.
float3 ripple(float2 p, float t, float foot, float gust) {
    float2 slope = 0.f;
    float length = 7.5f, steep = .022f, angle = .5f;
    for (int i=0; i<9; ++i) {
        float2 d = float2(cos(angle),sin(angle));
        float k = 6.2831853f/length;
        float warp = noise(p/length*.35f+float(i)*7.f)*6.f;
        float phase = dot(d,p)*k-sqrt(9.81f*k)*t+warp;
        slope += d*cos(phase)*steep*saturate(length/(foot*3.f)-1.f)*(.35f+1.1f*gust);
        length *= .66f;
        angle += 2.1f+.7f*float(i&1);
        steep *= .97f;
    }
    return normalize(float3(-slope.x,1.f,-slope.y));
}

fragment float4 recordSurface(Sheet in [[stage_in]], constant Frame &f [[buffer(1)]],
        texture2d_array<float> scan [[texture(0)]], texture2d<float> mirror [[texture(1)]],
        texture2d<float> bed [[texture(2)]], depth2d<float> cast [[texture(3)]], texture2d<float> tall [[texture(4)]], texture2d<float> ridge [[texture(5)]],
        float4 under [[color(0)]]) {
    float3 p = in.point;
    float t = f.eye.w;
    float3 v = normalize(f.eye.xyz-p);
    float far = length(f.eye.xyz-p);
    float foot = max(length(dfdx(p.xz)),length(dfdy(p.xz)));
    float gust = smoothstep(.36f,.68f,fbm(p.xz*float2(.0045f,.0105f)+t*.006f,4));
    float inside = 1.f-smoothstep(EDGE-80.f,EDGE-10.f,max(abs(p.x),abs(p.z)));
    float ground = mix(heightAt(tall,p.xz),groundAt(bed,p.xz,f),inside);
    // The bed slopes this way. Small waves turn to meet the shore as they slow.
    float2 rise = float2(groundAt(bed,p.xz+float2(1.5f,0),f)-groundAt(bed,p.xz-float2(1.5f,0),f),
                         groundAt(bed,p.xz+float2(0,1.5f),f)-groundAt(bed,p.xz-float2(0,1.5f),f));
    float2 toward = normalize(rise+1e-5f);
    float still = -ground;
    float pulse = noise(p.xz*.045f+float2(t*.05f,0.f));
    float run_up = 6.2f*sqrt(max(still,0.f))+t*1.35f+pulse*7.f;
    float swell = pow(.5f+.5f*sin(run_up),3.f);
    float shoal = inside*exp(-max(still,0.f)*1.1f)*saturate(.22f/foot);
    float depth = still+.050f*(swell-.35f)*shoal;
    float calm = smoothstep(0.f,1.6f,depth);
    float3 n = ripple(p.xz,t,foot,gust);
    n = normalize(n+float3(toward.x,0.f,toward.y)*.16f*cos(run_up)*swell*shoal);
    n = normalize(float3(n.x*(.55f+.45f*calm),n.y,n.z*(.55f+.45f*calm)));

    // Surface normal perturbation only. Preserve shoreline and water depth.
    float churn = 0.f;
    float4 flow = rakt::wash(p-aircraft(f),f.motion.xy,9.f,7.f,.32f);
    if (f.glow.w > 0.f && flow.z > 0.f) {
        float breakup = noise(p.xz*2.7f+t*.6f);
        float ring = flow.w*9.f-t*9.4f+breakup*2.6f;
        float fade = smoothstep(.03f,.40f,depth)*(1.f-smoothstep(.07f,.26f,foot));
        float2 slope = flow.xy*(.09f*cos(ring)+.028f*sin(ring*2.2f+breakup*4.f));
        n = normalize(n+float3(slope.x,0.f,slope.y)*fade);
        float spray = noise(p.xz*29.f-flow.xy*1.8f+t*.8f);
        float bubbles = mix(.35f,smoothstep(.35f,.76f,spray),1.f-smoothstep(.01f,.04f,foot));
        churn = fade*flow.z*smoothstep(.3f,.86f,breakup)*smoothstep(.16f,.96f,sin(ring))*bubbles;
    }
    float sun = ridgeAt(ridge,p.xz)*crownLight(cast,p,.8f,f,in.clip.xy);
    float3 light = f.color.xyz*sun;

    // Refract to the bed. Red goes first, so shallows turn green then blue.
    float3 down = refract(-v,n,.75f);
    depth = max(depth,0.f);
    float run = depth/max(-down.y,.25f);
    float2 q = p.xz+down.xz*run;
    float web = pow(1.f-abs(2.f*noise(q*.9f+t*.35f)-1.f),3.f)*pow(1.f-abs(2.f*noise(q*1.15f-t*.28f+5.f)-1.f),2.f);
    Plane refracted = {q,dfdx(q),dfdy(q)};
    float3 stones = depth > 14.f ? float3(0.f) : pebbles(scan,refracted)*.55f;
    float3 torch = headlight(p,float3(0,1,0),.6f,f);
    float3 floorLit = stones*(torch*1.6f+light*max(f.key.y,0.f)*(.42f+2.1f*web*exp(-depth*.35f))+ambient(float3(0,1,0),f)*.8f);
    float3 loss = exp(-(run+depth*.6f)*float3(.36f,.165f,.160f));
    float3 murk = float3(.0060f,.0190f,.0225f)*(torch*1.5f+light*max(f.key.y,0.f)*.55f+ambient(float3(0,1,0),f)*1.1f);
    float3 body = floorLit*loss+murk*(1.f-loss);

    // The mirrored pass is a real second view with its own detail history.
    float2 screen = in.clip.xy/float2(f.up.w,f.zenith.w);
    // Ripples average to nothing, so the image stays put along the shore. The
    // camera's own axes keep the stretch vertical when it banks.
    float3 push = float3(n.x,0.f,n.z);
    float2 bend = float2(dot(push,f.side.xyz)*.55f,-dot(push,f.forward.xyz)*1.25f);
    float2 plumb = normalize(float2(f.side.y,-f.up.y));
    bend = float2(-plumb.y,plumb.x)*bend.x+plumb*bend.y;
    bend *= smoothstep(0.f,1.2f,depth);
    float3 image = 0.f;
    float rough = (.0015f+.012f*gust)*saturate(far*.004f);
    for (int i=-2; i<=2; ++i) {
        float2 uv = clamp(screen+bend*.30f+plumb*float(i)*rough*smoothstep(0.f,2.5f,depth),.002f,.998f);
        float3 c = mirror.sample(hold,uv).rgb;
        image += c*c*4.f/5.f;
    }
    float facing = saturate(dot(v,n));
    float fresnel = .02f+.98f*pow(1.f-facing,5.f);
    fresnel = mix(fresnel,min(fresnel,.62f),gust*.6f);
    float3 color = mix(body,image,fresnel);
    float3 h = normalize(v+f.key.xyz);
    float tight = mix(900.f,160.f,saturate(foot*2.f+gust*.4f));
    color += light*.055f*sqrt(tight)*pow(saturate(dot(n,h)),tight)*(fresnel*6.f+.10f);

    // Thin lace where a small wave reaches the stones, broken along the shore.
    float2 drift = p.xz+toward*.22f*sin(run_up);
    float cells = 9.f;
    float2 g = drift*3.4f+.8f*(float2(noise(drift*1.7f),noise(drift*1.7f+9.f))-.5f), id = floor(g);
    float next = 9.f;
    for (int y=-1; y<=1; ++y) for (int x=-1; x<=1; ++x) {
        float2 c = id+float2(x,y);
        float d = length(c+float2(hash21(c),hash21(c+31.f))-g);
        if (d < cells) { next = cells; cells = d; } else next = min(next,d);
    }
    float fine = saturate(.05f/foot);
    float lace = mix(.30f,smoothstep(.16f,.02f,next-cells)+.35f*smoothstep(.55f,.75f,noise(drift*19.f)),fine);
    float broken = smoothstep(.36f,.66f,noise(p.xz*.21f+float2(0.f,t*.03f)))*.8f+.2f;
    float lip = smoothstep(.105f,.0f,depth)*(.35f+.65f*swell);
    float crest = smoothstep(.62f,.98f,swell)*smoothstep(.85f,.08f,depth)*.55f;
    float foam = saturate((lip+crest)*lace*broken*1.25f+lip*lip*.16f*broken)*inside*shoal;
    foam = saturate(foam+churn*(.4f+.6f*lace)*.41f);
    float4 lake = develop(haze(color,p,f),f,in.clip.xy);
    // The last centimetres are clear, so the wet stones below show through.
    lake = mix(under,lake,mix(1.f,smoothstep(0.f,.17f,depth),inside));
    float3 white = float3(.62f,.65f,.66f)*(torch*.40f+light*(.16f+.36f*max(f.key.y,0.f))+ambient(float3(0,1,0),f)*.85f);
    return mix(lake,develop(haze(white,p,f),f,in.clip.xy),foam*.80f);
}
#endif

// ---------------------------------------------------------------- sky and resolve
#if defined(PASS_SKY) || defined(PASS_RESOLVE) || defined(PASS_RIDGE)
struct Cover { float4 clip [[position]]; float3 ray; float2 uv; };

vertex Cover drawWorld(uint id [[vertex_id]], constant Frame &f [[buffer(1)]]) {
    float2 p = float2(id == 1u ? 3.f : -1.f,id == 2u ? 3.f : -1.f);
    float3 ray = f.forward.xyz+f.side.xyz*p.x*160.f/f.side.w+f.up.xyz*p.y*90.f/f.side.w;
    return {float4(p,1e-7f,1.f),ray,float2(p.x,-p.y)*.5f+.5f};
}
#endif

#if defined(PASS_SKY)
fragment float4 recordSurface(Cover in [[stage_in]], constant Frame &f [[buffer(1)]]) {
    float3 d = normalize(in.ray);
    float3 color = clouds(d,firmament(d,heaven(d,f),f),f);
    float3 low = mix(f.horizon.xyz,f.zenith.xyz,.42f)*.80f;
    return develop(mix(color,low,smoothstep(.05f,-.03f,d.y)*.8f),f,in.clip.xy);
}
#endif

#if defined(PASS_RIDGE)
fragment float4 recordSurface(Cover in [[stage_in]], constant Frame &f [[buffer(1)]], texture2d<float> tall [[texture(0)]]) {
    float2 p = in.uv*12800.f-6400.f;
    return float4(ridgeLight(tall,float3(p.x,max(heightAt(tall,p),0.f)+3.f,p.y),f));
}
#endif

#if defined(PASS_RESOLVE)
fragment float4 recordSurface(Cover in [[stage_in]], texture2d<float> scene [[texture(0)]]) {
    float2 px = 1.f/float2(scene.get_width(),scene.get_height());
    float3 c = scene.sample(hold,in.uv).rgb*.4f;
    for (int i=0; i<4; ++i) c += scene.sample(hold,in.uv+px*float2(i&1 ? .75f : -.75f,i&2 ? .75f : -.75f)).rgb*.15f;
    return float4(c,1.f);
}
#endif
