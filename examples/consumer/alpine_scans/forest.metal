// Distant firs. PASS_BAKE photographs each scanned fir from sixteen sides and
// five heights at startup. PASS_TREE and PASS_TREE_CAST draw one of those
// views on a two-triangle card. The host appends this file to valley.metal.
#if defined(PASS_BAKE) || defined(PASS_TREE) || defined(PASS_TREE_CAST)

constant float2 CARD = float2(6.8f,15.3f);          // half size in model metres
constant float2 SIDES = float2(16.f,5.f);           // turns, then heights
constant float CLIMB = .30f;                        // radians between heights

// The same basis bakes a view and places its card.
void cardBasis(float3 toward, thread float3 &right, thread float3 &up) {
    right = normalize(float3(toward.z,0.f,-toward.x)+float3(1e-5f,0.f,0.f));
    up = cross(toward,right);
}
#endif

#if defined(PASS_BAKE)
struct Bake { float4 middle; float4 mode; };        // x: 0 colour, 1 normals

struct Print { float4 clip [[position]]; float2 uv; float3 normal; float open; uint material [[flat]]; };

vertex Print drawWorld(uint id [[vertex_id]], uint view [[instance_id]],
        device const Point3 *mesh [[buffer(0)]], constant Bake &b [[buffer(1)]]) {
    Point3 v = mesh[id];
    float turn = 6.2831853f*float(view%16u)/SIDES.x, rise = CLIMB*float(view/16u);
    float3 toward = float3(cos(rise)*sin(turn),sin(rise),cos(rise)*cos(turn)), right, up;
    cardBasis(toward,right,up);
    float3 q = float3(v.place)-b.middle.xyz;
    float2 at = float2(dot(q,right),dot(q,up))/CARD;
    float2 cell = (float2(view%16u,view/16u)+.5f+at*.5f)/SIDES;
    Print out;
    out.clip = float4(cell.x*2.f-1.f,1.f-cell.y*2.f,.5f+dot(q,toward)/48.f,1.f);
    out.uv = float2(v.uv);
    out.normal = (float3(v.normal&255u,(v.normal>>8)&255u,(v.normal>>16)&255u)-128.f)/127.f;
    out.material = v.word>>24;
    out.open = float(v.word&255u)/255.f;
    return out;
}

// Clear alpha is one, so alpha stores what is empty. Colour stays linear in
// square-root steps and both images are weighted by cover for clean mips.
fragment float4 recordSurface(Print in [[stage_in]], constant Bake &b [[buffer(1)]],
        texture2d_array<float> skin [[texture(0)]], texture2d_array<float> scan [[texture(2)]]) {
    float3 base;
    if (in.material == 1u) {
        float3 bark = scan.sample(wrap,in.uv*float2(1.f,1.76f),8u).rgb;
        base = mix(float3(grey(bark)),bark,.55f)*.62f*(.60f+.45f*in.open);
    } else {
        float4 c;
        if (coverage(skin,in.uv,c) < .45f) discard_fragment();
        base = min(c.rgb/max(c.a,.12f),.42f)*.62f;
        base = mix(float3(grey(base)),base,.66f);
    }
    if (b.mode.x > .5f) return float4(normalize(in.normal)*.5f+.5f,in.open*.98f);
    return float4(sqrt(base),0.f);
}
#endif

#if defined(PASS_TREE) || defined(PASS_TREE_CAST)
struct Card {
    float4 clip [[position]];
    float3 point;
    float2 at;
    float2 view [[flat]];
    float2 facing [[flat]];
    float ridge;
    float tint [[flat]];
    float open [[flat]];
    float lift;
    float scale [[flat]];
    float fade [[flat]];
    uint layer [[flat]];
};

vertex Card drawWorld(uint id [[vertex_id]], uint slot [[instance_id]], constant Frame &f [[buffer(1)]],
        device const Item *items [[buffer(2)]], device const uint *ids [[buffer(3)]],
        texture2d<float> ridge [[texture(0)]]) {
    constexpr float2 corner[6] = {float2(-1,-1),float2(1,-1),float2(-1,1),float2(1,-1),float2(1,1),float2(-1,1)};
    uint word = ids[slot];
    Item it = items[word&0xfffffu];
#if defined(PASS_TREE_CAST)
    float3 toward = f.key.xyz;
#else
    float3 toward = normalize(f.eye.xyz-it.sphere.xyz);
#endif
    float3 right, up;
    cardBasis(toward,right,up);
    float c = cos(it.yaw), s = sin(it.yaw);
    float3 model = float3(toward.x*c-toward.z*s,toward.y,toward.x*s+toward.z*c);
    Card out;
    out.at = corner[id];
    float2 half2 = CARD*it.scale*float2(1.f,mix(1.f,it.stretch,up.y));
    float3 p = it.sphere.xyz+right*corner[id].x*half2.x+up*corner[id].y*half2.y;
    out.point = p;
    out.view = float2(fract(atan2(model.x,model.z)/6.2831853f+1.f)*SIDES.x,clamp(asin(clamp(model.y,-1.f,1.f))/CLIMB,0.f,SIDES.y-1.001f));
    out.facing = float2(c,s);
    out.tint = it.tint;
    out.open = it.open*.4f+.6f;
    out.lift = p.y-it.place.y;
    out.scale = it.scale;
    out.layer = (word>>20)&15u;
    out.fade = meshFade(word,it,f);
#if defined(PASS_TREE_CAST)
    out.clip = castPosition(p,f);
    out.ridge = 1.f;
#else
    out.clip = project(p,f);
    out.ridge = ridgeAt(ridge,float2(it.place.x,it.place.z));
#endif
    return out;
}

// Neighbouring views blend by pixel pattern, so a passing tree turns smoothly.
float2 cardUV(Card in, float2 pixel, thread float &level) {
    float a = fract(52.9829189f*fract(dot(floor(pixel)+float2(11.f,5.f),float2(.06711056f,.00583715f))));
    float b = fract(52.9829189f*fract(dot(floor(pixel)+float2(3.f,29.f),float2(.00583715f,.06711056f))));
    float2 cell = floor(in.view)+step(float2(a,b),fract(in.view));
    cell.x = fmod(cell.x,SIDES.x);
    float2 local = float2(.5f+in.at.x*.5f,.5f+in.at.y*.5f);
    float2 texels = float2(128.f,288.f);
    float foot = max(length(dfdx(in.at)*texels*.5f),length(dfdy(in.at)*texels*.5f));
    level = clamp(log2(max(foot,1.f)),0.f,4.f);
    float2 rim = exp2(level)*.75f/texels;
    return (cell+clamp(local,rim,1.f-rim))/SIDES;
}

#if defined(PASS_TREE_CAST)
fragment float4 recordSurface(Card in [[stage_in]], texture2d_array<float> look [[texture(0)]]) {
    float mip;
    // The shadow map slides with the drone, so its pixels cannot choose the
    // view. A grid on the tree can, and keeps each shadow still.
    float2 uv = cardUV(in,(in.at+1.f)*float2(64.f,144.f),mip);
    if (1.f-look.sample(hold,uv,in.layer,level(mip)).a < .42f) discard_fragment();
    // A crown lets light through between its boughs. The gaps are fixed to the
    // tree, so dapples on the ground hold still.
    float gaps = noise(in.at*float2(7.f,17.f)+in.tint*91.f)*.65f+noise(in.at*float2(19.f,43.f)+in.tint*37.f)*.35f;
    if (gaps < .50f && abs(in.at.x) > .06f) discard_fragment();
    return float4(1.f);
}
#else
constexpr sampler smoothMip(filter::linear,mip_filter::linear,address::clamp_to_edge);

fragment float4 recordSurface(Card in [[stage_in]], constant Frame &f [[buffer(1)]],
        texture2d_array<float> look [[texture(0)]], texture2d_array<float> form [[texture(1)]], depth2d<float> cast [[texture(3)]]) {
    if (dissolved(in.fade,in.clip.xy)) discard_fragment();
    float mip;
    float2 uv = cardUV(in,in.clip.xy,mip);
    float4 c = look.sample(smoothMip,uv,in.layer,level(mip));
    float cover = 1.f-c.a;
    if (cover < .42f) discard_fragment();
    float4 g = form.sample(smoothMip,uv,in.layer,level(mip));
    float3 n = g.xyz/cover*2.f-1.f;
    float open = saturate((g.a-c.a)/cover)*in.open;
    n = normalize(float3(n.x*in.facing.x+n.z*in.facing.y,n.y,n.z*in.facing.x-n.x*in.facing.y));
    float3 p = in.point;
    if (f.moon.w > 0.f && p.y < -.8f) discard_fragment();
    // From here on this matches the needle material, so a card and the mesh it
    // replaces agree. The card is flat, so step out to the crown's own surface.
    float3 base = c.rgb/cover;
    base *= base*mix(float3(.66f,.80f,.82f),float3(1.10f,.98f,.70f),in.tint)*(.78f+.40f*fract(in.tint*7.3f));
    float3 view = normalize(f.eye.xyz-p);
    float light = in.ridge*crownLight(cast,p+n*2.6f*in.scale+f.key.xyz*.5f,.9f,f,in.clip.xy);
    float front = saturate(dot(n,f.key.xyz)*.62f+.38f);
    float through = .55f*pow(saturate(dot(-view,f.key.xyz)),3.f);
    float inner = open*open;
    float3 color = base*(f.color.xyz*light*(front*front*(.25f+.75f*inner)+through*open)*.95f+ambient(n,f)*(.48f+.80f*inner));
    color += base*headlight(p,n,.8f,f)*(.35f+.65f*inner)*1.15f;
    return develop(haze(color,p,f),f,in.clip.xy);
}
#endif
#endif
