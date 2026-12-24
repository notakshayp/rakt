// The reusable engine/atlas_filter.metal helpers precede this game shader.
struct Lens { float4 eye, side, up, forward; };
struct Card { float4 clip [[position]]; float4 settings [[flat]]; };
vertex Card drawWorld(uint i [[vertex_id]],device const uint4 *mesh [[buffer(0)]],
                      constant Lens &c [[buffer(1)]]) {
    return {float4(as_type<float2>(mesh[i].xy),.5f,1.f),c.eye};
}

// Independent four-tap reference. Never sample an atlas gutter.
static int axis_index(int p,int size,bool mirrored) {
    int period = mirrored ? 2*size : size;
    int a = ((p%period)+period)%period;
    return a < size ? a : period-1-a;
}
static float4 unpadded(texture2d<float> sheet,int2 origin,int side,float2 uv,bool mirror,uint mip) {
    float2 coord = uv*float(side)-.5f;
    int2 p = int2(floor(coord));
    float2 f = fract(coord);
    float4 c = 0.f;
    for (int j=0;j<2;j++) for (int i=0;i<2;i++) {
        int2 q = int2(axis_index(p.x+i,side,mirror),axis_index(p.y+j,side,mirror));
        c += sheet.read(uint2(origin+q),mip)*(i ? f.x : 1.f-f.x)*(j ? f.y : 1.f-f.y);
    }
    return c;
}

fragment float4 recordSurface(Card c [[stage_in]],texture2d<float> sheet [[texture(1)]]) {
    float2 coord = c.clip.xy*(2.f/c.settings.x);
    uint2 tile = uint2(coord);
    uint id = tile.x+tile.y*2u;
    float2 st = fract(coord);
    float k = .45f + st.y*1.6f;
    float2 uv = float2(st.x-.5f,st.y-.36f)*(4.f/k)+float2(c.settings.w,-.12f);
    // Repeated stone and its mirrored chart have a non-linear vein warp.
    if (id >= 2u) uv += .11f*sin(uv.yx*6.8f + .17f);
    float2 dx = dfdx(uv), dy = dfdy(uv);
    uint mode = id == 3u ? 2u : 1u;
    uint extent = sheet.get_width()/4u;
    uint2 origin = uint2(1u+tile*8u)*(extent/4u);
    float4 sampleColor = rakt::atlas_filter(sheet,float2(origin),float2(extent),uv,dx,dy,mode);
    uint mip = rakt::atlas_level(float2(extent),dx,dy,sheet.get_num_mip_levels());
    float4 reference = unpadded(sheet,int2(origin>>mip),int(extent>>mip),uv,mode==2u,mip);
    float2 wrong = rakt::atlas_fold(uv,mode);
    uint foldedMip = rakt::atlas_level(float2(extent),dfdx(wrong),dfdy(wrong),sheet.get_num_mip_levels());
    float3 n = rakt::atlas_normal(sampleColor.xyz,uv,mode,-1.f);
    float2 signs = mode==2u ? float2(1.f-2.f*(floor(uv)-2.f*floor(uv*.5f))) : float2(1.f);
    bool badNormal = n.x*signs.x <= 0.f || n.y*signs.y >= 0.f || abs(length(n)-1.f) > .0001f;
    if (c.settings.y > .5f) {
        bool leaked = any(abs(sampleColor-reference) > .015f);
        return float4(leaked ? 1.f : 0.f,mip != foldedMip ? 1.f : 0.f,
                      c.settings.z > .5f && badNormal ? 1.f : 0.f,1.f);
    }
    if (c.settings.z > .5f) return float4(n*.5f+.5f,1.f);
    if (id == 1u && sampleColor.a < .5f) return float4(.02f,.06f,.15f,1.f);
    return float4(sqrt(saturate(sampleColor.rgb)),1.f);
}
