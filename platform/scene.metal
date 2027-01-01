#include <metal_stdlib>
using namespace metal;

struct Lens {
    float4 eye, side, up, forward, lens, water, settings, point, energy;
    float4 skySunExposure, skyDirect, skyHorizon, skyZenith;
};

struct SurfaceVertex {
    float4 clip [[position]];
    float3 world;
    float2 uv;
    float2 cuts;
    float3 tint;
    uint flags [[flat]];
    float3 settings [[flat]];
    uint4 island [[flat]];
    float3 toEye;
    float receiverY;
};

// Surface word high byte: 0x80 mapped, 0x40 alpha-tested, 0x20 reflector.
// Mapped vertices use the low two bytes as UNORM8 UVs in the packed sheet.
vertex SurfaceVertex drawWorld(uint index [[vertex_id]], device const uint4 *mesh [[buffer(0)]],
                               constant Lens &c [[buffer(1)]], device const uint4 *islands [[buffer(2)]]) {
    const uint4 v = mesh[index];
    const float3 world = as_type<float3>(v.xyz);
    float3 q = world-c.eye.xyz;
    float receiverY = q.y;
#ifdef RAKT_CLUSTERED_LIGHTS
    if (c.settings.z > 0.f) {
        // In a lit pass the two legacy point-lamp rows hold the low
        // lens offset and the main eye height, split before narrowing.
        q -= c.point.xyz;
        receiverY = (world.y-c.energy.x)-c.energy.y;
    }
#endif
    const float z = dot(q,c.forward.xyz);
    const float2 xy = float2(dot(q,c.side.xyz),dot(q,c.up.xyz)) + c.lens.xy*z;
    const float4 clip = float4(xy*c.side.w/float2(c.lens.z,90.f),c.forward.w,z);
    const float2 cuts = float2((world.y-c.water.x)*c.water.y,c.lens.w > 0.f ? c.lens.w-z : 1.f);
    const float3 color = float3((v.w>>16)&255u,(v.w>>8)&255u,v.w&255u)/255.f;
    const uint flags = v.w>>24;
    // upload_chunk validates all references before the mesh becomes resident.
    const uint slot = (v.w>>18)&63u;
    const uint4 island = flags == 0xd0u ? islands[slot] : uint4(slot,0,0,0);
    const float repeatCount = (flags == 0xd0u || flags == 0x98u) ? float(1u+((v.w>>16)&3u)) : 1.f;
    return {clip,world,color.yz*repeatCount,cuts,color,flags,c.settings.xyz,island,-q,receiverY};
}

#ifndef RAKT_MATERIAL
#define RAKT_MATERIAL(sample, world, flags) (sample)
#endif

struct SceneMap { float4 albedo, rough, transform, settings; };

static float foldAxis(float uv,uint mode) {
    return mode == 0u ? saturate(uv) : mode == 1u ? fract(uv) :
                        1.f-abs(fract(uv*0.5f)*2.f-1.f);
}

// Matches rakt.spatial.atlas_wrap_code in the Blood upload path.
static float2 foldChart(float2 uv,uint code) {
    const uint v = code < 4u ? code : (code >> 2)-1u;
    return float2(foldAxis(uv.x,code & 3u),foldAxis(uv.y,v));
}

static float2 islandUV(float2 uv,float4 rect,float mode) {
    const float2 local = foldChart(uv,uint(mode));
    return rect.xy+local*rect.zw;
}

#ifdef RAKT_CLUSTERED_LIGHTS
// Insert the engine's shared lamp and cascade functions once, at startup.
struct SceneLightModel {
    device const float *values_scene;
    texture2d<float,access::read> lamp_far;
    // RAKT_SCENE_LIGHT_MODEL
};
#endif

fragment float4 recordSurface(SurfaceVertex v [[stage_in]], texture2d<float> mask [[texture(0)]],
                              texture2d<float> atlas [[texture(1)]], texture2d<float> rough [[texture(2)]],
                              device const SceneMap *maps [[buffer(0)]]
#ifdef RAKT_CLUSTERED_LIGHTS
                              ,device const float *lights [[buffer(1)]]
                              ,texture2d<float,access::read> localDepth [[texture(3)]]
#endif
                             ) {
    constexpr sampler linearMap(coord::normalized, address::clamp_to_edge, filter::linear, mip_filter::linear);
    constexpr sampler coverage(coord::normalized, address::repeat, filter::nearest, mip_filter::nearest);
    bool wet = (v.flags & 32u) != 0;
    float4 texel = atlas.sample(linearMap,v.uv);
    const float alpha = mask.sample(coverage,v.uv).r;
    // Reflection changes only the view height. Interpolate small offsets
    // from the lighting eye for both camera and reflected receivers.
    const float3 receiver = float3(-v.toEye.x,v.receiverY,-v.toEye.z);
    const float3 surface = v.settings.z > 0.f ? receiver : v.world;
    const float3 n = cross(dfdx(surface),dfdy(surface));
    const float3 normal = n * rsqrt(max(dot(n,n),1.e-20f));
    const float2 dx = dfdx(v.uv), dy = dfdy(v.uv);
    if (v.flags == 0x98u) {
        const SceneMap m = maps[v.island.x];
        const float2 uv = islandUV(v.uv,m.albedo,m.settings.x);
        const float2 span = m.albedo.zw;
        if (m.settings.z > 0.f) {
            texel = atlas.sample(coverage,uv,gradient2d(dx*span,dy*span));
            if (round(texel.a*255.f) < m.settings.z) discard_fragment();
        } else {
            texel = atlas.sample(linearMap,uv,gradient2d(dx*span,dy*span));
        }
        const float2 dataUV = islandUV(v.uv*m.transform.xy+m.transform.zw,m.rough,m.settings.y);
        const float2 scale = m.transform.xy*m.rough.zw;
        texel.a = rough.sample(linearMap,dataUV,gradient2d(dx*scale,dy*scale)).r;
        wet = m.settings.w > 0.f;
    }
    if (v.flags == 0xd0u) {
        // Take derivatives before folding UVs to avoid selecting a coarser
        // mip right at a wrap seam. Each level has its own padded islands.
        const uint mode = v.island.w >> 8;
        const float2 local = foldChart(v.uv,mode);
        const float scale = float(v.island.z)/float(atlas.get_width());
        const float2 uv = float2(v.island.xy)/float(atlas.get_width())+local*scale;
        texel = atlas.sample(coverage,uv,gradient2d(dx*scale,dy*scale));
        if (round(texel.a*255.f) < float(v.island.w&255u)) discard_fragment();
        texel.a = 0.25f;
    }
    if (any(v.cuts < 0.f) || (wet && v.settings.y < 1.5f)) discard_fragment();
    if (v.flags != 0xd0u && (v.flags & 64u) && alpha < v.settings.x) discard_fragment();
    const float4 base = (v.flags & 128u) ? texel : float4(v.tint,0.25f);
    const float4 m = saturate(RAKT_MATERIAL(base,v.world,v.flags));
#ifdef RAKT_CLUSTERED_LIGHTS
    if (v.settings.z > 0.f) {
        // Use the geometric normal before raster depth discontinuities and
        // face the visible side, including in the reflected view.
        const float3 outwards = dot(normal,v.toEye) >= 0.f ? normal : -normal;
        SceneLightModel model = {lights,localDepth};
        const float3 display = model.sceneLight(receiver,outwards,m.rgb);
        return float4(display,wet ? 0.5f+0.5f*m.a : 0.25f);
    }
#endif
    const float3 sun = normalize(float3(-0.35f,0.86f,0.45f));
    const float diffuse = 0.5f+0.5f*abs(dot(normal,sun));
    float3 shaded = diffuse*m.rgb;
    if (v.flags == 0x98u && !wet) {
        const float3 halfway = sun+normalize(v.toEye);
        const float nh = saturate(abs(dot(normal,halfway))*rsqrt(max(dot(halfway,halfway),1.e-10f)));
        shaded += 0.25f*(1.f-m.a)*powr(nh,mix(64.f,4.f,m.a));
    }
    // Preserve zero alpha for a clear texel. Wet pixels carry roughness.
    return float4(shaded,wet ? 0.5f+0.5f*m.a : 0.25f);
}

#ifdef RAKT_SURFACE_MAPS
struct MappedCorner {
    float4 clip [[position]];
    float2 cuts;
    float3 toEye;
    float3 axis;
    float3 tangent;
    float4 uv;
    float sign [[flat]];
    uint slot [[flat]];
};

vertex MappedCorner drawMapped(uint index [[vertex_id]],device const uint4 *mesh [[buffer(0)]],
        constant Lens &c [[buffer(1)]],device const float4 *basis [[buffer(3)]]) {
    const float3 p = as_type<float3>(mesh[index].xyz);
    const float3 d = p-c.eye.xyz;
    const float z = dot(d,c.forward.xyz);
    const float2 xy = float2(dot(d,c.side.xyz),dot(d,c.up.xyz))+c.lens.xy*z;
    const float4 clip = float4(xy*c.side.w/float2(c.lens.z,90.f),c.forward.w,z);
    const float2 cuts = float2((p.y-c.water.x)*c.water.y,c.lens.w > 0.f ? c.lens.w-z : 1.f);
    const float4 n = basis[3u*index];
    const float4 t = basis[3u*index+1u];
    return {clip,cuts,-d,n.xyz,t.xyz,basis[3u*index+2u],t.w,uint(n.w)};
}

struct MappedShading {
    device const float *mapData;
    device const uint *mapPixels;
    device const float *mapLight;
    // RAKT_MAP_CALCULATION
};

fragment float4 recordMapped(MappedCorner v [[stage_in]],device const float *data [[buffer(2)]],
        device const uint *texels [[buffer(3)]],device const float *lights [[buffer(4)]]) {
    const float4 dx = dfdx(v.uv), dy = dfdy(v.uv);
    if (any(v.cuts < 0.f)) discard_fragment();
    MappedShading m = {data,texels,lights};
    const float4 lit = m.shadeMapped(float4(v.axis,float(v.slot)),float4(v.tangent,v.sign),v.toEye,v.uv,dx,dy);
    // Alpha 1/8 tags a complete, exposed opaque surface. The regular
    // scene uses zero for sky, 1/4 for solids and at least 1/2 for water.
    return float4(lit.rgb,0.125f);
}
#endif

struct Screen { float4 clip [[position]]; };

vertex Screen coverScreen(uint id [[vertex_id]]) {
    const float2 uv = float2((id << 1u) & 2u, id & 2u);
    return {float4(uv*2.f-1.f,0.f,1.f)};
}

static float visibility(float3 world,float3 normal,constant Lens &l,depth2d<float, access::read> shadow) {
    const float3 d = world-l.eye.xyz;
    const float z = dot(d,l.forward.xyz);
    if (z <= l.forward.w || (l.lens.w > 0.f && z > l.lens.w)) return 1.f;
    const float2 xy = float2(dot(d,l.side.xyz),dot(d,l.up.xyz))/z + l.lens.xy;
    const float2 uv = 0.5f+xy*l.side.w/float2(2.f*l.lens.z,-180.f);
    if (any(uv < 0.f) || any(uv >= 1.f)) return 1.f;
    const int2 size = int2(shadow.get_width(),shadow.get_height());
    const float2 pixel = uv*float2(size)-0.5f;
    const int2 base = int2(floor(pixel));
    // Project the receiver plane onto each shadow texel centre. Comparing the
    // same z at every tap causes stripes on faces nearly parallel to the rays.
    const float plane = dot(normal,d);
    float amount = 0.f;
    for (int y=0;y<2;y++) for (int x=0;x<2;x++) {
        const int2 tap = clamp(base+int2(x,y),int2(0),size-1);
        const float2 delta = (float2(tap)-pixel)/float2(size)*float2(2.f*l.lens.z,-180.f)/l.side.w;
        const float change = dot(normal,delta.x*l.side.xyz+delta.y*l.up.xyz);
        const float slope = abs(plane)>1.e-6f ? clamp(change/plane,-0.05f/z,0.05f/z) : 0.f;
        const float wanted = l.forward.w*(1.f/z+slope);
        const float2 f = fract(pixel);
        const float weight = (x ? f.x : 1.f-f.x)*(y ? f.y : 1.f-f.y);
        amount += weight*(shadow.read(uint2(tap)) > wanted*1.0015f ? 0.42f : 1.f);
    }
    return amount;
}

// Match rakt.atmosphere.sky for a normalized world-space ray.
static float3 atmosphericSky(constant Lens &c,float3 dir) {
    const float3 dome = mix(c.skyHorizon.rgb,c.skyZenith.rgb,smoothstep(0.f,1.f,dir.y*1.5f));
    const float cosine = dot(c.skySunExposure.xyz,dir);
    const float glow = smoothstep(0.f,1.f,(cosine-0.87f)/0.13f);
    const float disk = smoothstep(0.f,1.f,(cosine-0.99965f)/0.0002f);
    return dome+c.skyDirect.rgb*(0.55f*glow*glow+18.f*disk);
}

static float3 sceneDisplay(float3 rgb,float exposure) {
    // Match rakt.lighting.tonemap when a shared exposure is present.
    if (exposure > 0.f) {
        const float3 lit = max(rgb,0.f)*exposure;
        return sqrt(lit/(1.f+lit));
    }
    return sqrt(saturate(rgb));
}

fragment float4 developScene(Screen v [[stage_in]], constant Lens &c [[buffer(0)]],
    constant Lens &light [[buffer(1)]],texture2d<float,access::read> material [[texture(0)]],
    depth2d<float,access::read> depth [[texture(1)]],texture2d<float,access::read> mirror [[texture(2)]],
    depth2d<float,access::read> shadow [[texture(3)]]) {
    const uint2 pixel = uint2(v.clip.xy);
    const float2 uv = v.clip.xy/float2(depth.get_width(),depth.get_height());
    const float rz = depth.read(pixel);
#ifdef RAKT_SURFACE_MAPS
    const float4 mapped = material.read(pixel);
    if (rz > 0.f && mapped.a > 0.f && mapped.a < 0.2f) return float4(mapped.rgb,1.f);
#endif
    const float2 xy = (uv-0.5f)*float2(2.f*c.lens.z,-180.f)/c.side.w - c.lens.xy;
    const float3 ray = c.forward.xyz+c.side.xyz*xy.x+c.up.xyz*xy.y;
    const float exposure = c.skySunExposure.w;
    const float3 sky = exposure > 0.f ? atmosphericSky(c,normalize(ray)) :
        mix(float3(0.12f,0.32f,0.55f),float3(0.92f,0.79f,0.55f),smoothstep(0.f,0.75f,uv.y));
    const float3 world = c.eye.xyz+ray*(c.forward.w/max(rz,1.e-6f));
    const float3 n = cross(dfdx(world),dfdy(world));
    const float3 normal = n*rsqrt(max(1.e-24f,dot(n,n)));
    if (rz <= 0.f) return float4(sceneDisplay(sky,exposure),1.f);
    const float4 base = material.read(pixel);
    // Clustered lighting is developed in the forward pass so even bright
    // surfaces fit in the RGBA8 target. Apply exposure exactly once.
    const bool developed = c.settings.z > 0.f;
    float3 rgb = base.rgb;
    if (!developed) rgb *= visibility(world,normal,light,shadow);
    // Finite window and near-field clamp match rakt.lighting.incident.
    // The resolve handles two-sided surfaces. A disabled source has radius zero.
    if (!developed && c.point.w > 0.f) {
        const float3 delta = c.point.xyz - world;
        const float distance2 = dot(delta,delta);
        const float radius2 = c.point.w*c.point.w;
        if (distance2 < radius2 && distance2 > 1.e-14f) {
            const float window = 1.f - distance2/radius2;
            const float cosNL = abs(dot(normal,delta*rsqrt(distance2)));
            rgb += base.rgb*c.energy.rgb*(window*window*cosNL/max(0.01f,distance2));
        }
    }
    if (base.a >= 0.5f) {
        // Eye and basis reflected together. A point on the plane maps to the same pixel.
        const float4 reflection = mirror.read(pixel);
        const float roughness = saturate(2.f*base.a-1.f);
        const float grazing = 1.f-abs(normalize(ray).y);
        const float weight = (0.38f+0.6f*grazing*grazing)*(1.f-roughness);
        const float3 reflectedRay = float3(ray.x,-ray.y,ray.z);
        const float3 reflectedSky = exposure > 0.f ? atmosphericSky(c,normalize(reflectedRay)) : sky;
        const float3 clearSky = developed ? sceneDisplay(reflectedSky,exposure) : reflectedSky;
        rgb = mix(rgb,reflection.a > 0.f ? reflection.rgb : clearSky,weight);
        rgb = mix(rgb,developed ? sceneDisplay(sky,exposure) : sky,0.52f*smoothstep(0.83f,1.f,grazing));
    }
    return float4(developed ? rgb : sceneDisplay(rgb,exposure),1.f);
}
