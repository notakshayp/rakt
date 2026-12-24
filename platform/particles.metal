#include <metal_stdlib>
using namespace metal;

// All trajectory and coverage decisions use the same integer lattice
// as the Blood reference. The immutable seed remains valid across cuts.
struct Camera {
    uint4 state;
    uint4 quality;
    uint4 ab;
    uint4 cd;
};
struct Path {
    int2 origin, velocity, force;
    uint rank;
};
struct Sprite {
    int2 a, b, c, d;
    int2 lo, hi;
};
struct Varying {
    float4 pixel [[position]];
    int4 head [[flat]];
    int4 tail [[flat]];
    uint4 ink [[flat]];
    int4 ab [[flat]];
    int4 cd [[flat]];
};

static uint roll(uint x) {
    x += 2654435769u;
    x = (x ^ (x >> 16u)) * 2246822507u;
    x = (x ^ (x >> 13u)) * 3266489909u;
    return x ^ (x >> 16u);
}
static int sample_offset(uint x, uint n) {
    return int(x % (n*2u+1u)) - int(n);
}
static Path trajectory(device const uint4 *e, uint seed) {
    uint r = roll(seed ^ e[0].x);
    uint h = roll(r);
    uint j = roll(h);
    uint k = roll(j);
    int2 p = int2(e[0].zw)-16384+int2(sample_offset(r,e[1].x),sample_offset(h,e[1].x));
    int2 v = int2(e[1].yz)-16+int2(sample_offset(j,e[1].w),sample_offset(k,e[1].w));
    return {p,v,int2(e[2].xy)-16,roll(k)%1000u};
}
static int2 point_at(Path p,int t) {
    return p.origin+t*p.velocity+((t*(t-1))/2)*p.force;
}
static Sprite particle(Path p,int age,int r,uint kind) {
    int2 a = point_at(p,age);
    int2 b = point_at(p,max(0,age-1));
    int2 c = point_at(p,max(0,age-2));
    int2 d = point_at(p,max(0,age-3));
    int2 lo = min(a,b), hi = max(a,b);
    if (kind == 3u) { lo = min(lo,min(c,d)); hi = max(hi,max(c,d)); }
    return {a,b,c,d,lo-r,hi+r};
}

kernel void compactParticles(device const uint4 *input [[buffer(0)]],
                             constant Camera &cam [[buffer(1)]],
                             device atomic_uint *args [[buffer(2)]],
                             device uint *members [[buffer(3)]],
                             uint i [[thread_position_in_grid]]) {
    const uint count = cam.state.y;
    if (i >= count) return;
    const uint4 slot = input[i];
    if (slot.y >= cam.quality.y || cam.state.x < slot.z || cam.state.x-slot.z >= slot.w) return;
    device const uint4 *e = input + count + 4u*slot.y;
    const uint kind = e[0].y;
    const Path p = trajectory(e,slot.x);
    const Sprite s = particle(p,int(cam.state.x-slot.z),int(e[2].w),kind);
    if (s.a.y <= int(e[2].z)-16384) return;
    atomic_fetch_add_explicit(args+16,1u,memory_order_relaxed);
    const int2 view = int2(cam.state.zw)-16384;
    if (any(s.hi < view) || any(s.lo >= view+int2(320,180))) {
        atomic_fetch_add_explicit(args+17,1u,memory_order_relaxed);
        return;
    }
    const uint budget = cam.quality.x;
    if (p.rank >= budget+e[3].x*(1000u-budget)/1000u) {
        atomic_fetch_add_explicit(args+18,1u,memory_order_relaxed);
        return;
    }
    // There is at most one append per slot, with a full pool per list.
    device atomic_uint *counter = args+kind*4u+1u;
    uint at = atomic_load_explicit(counter,memory_order_relaxed);
    while (at < count) {
        if (atomic_compare_exchange_weak_explicit(counter,&at,at+1u,memory_order_relaxed,memory_order_relaxed)) {
            members[count*kind+at] = i;
            atomic_fetch_add_explicit(args+19,roll(slot.x),memory_order_relaxed);
            return;
        }
    }
    atomic_fetch_add_explicit(args+20,1u,memory_order_relaxed);
}

vertex Varying drawWorld(uint id [[vertex_id]], uint instance [[instance_id]],
                          device const uint4 *input [[buffer(0)]],
                          constant Camera &cam [[buffer(1)]],
                          device const uint *members [[buffer(2)]]) {
    const uint4 slot = input[members[instance]];
    device const uint4 *e = input + cam.state.y + 4u*slot.y;
    const uint kind = e[0].y;
    const int r = int(e[2].w);
    const Path p = trajectory(e,slot.x);
    const Sprite s = particle(p,int(cam.state.x-slot.z),r,kind);
    const int2 view = int2(cam.state.zw)-16384;
    const int2 lo = (kind <= 1u ? s.a-r : s.lo)-view;
    const int2 hi = (kind <= 1u ? s.a+r : s.hi)-view+1;
    const uint corner = id < 3u ? id : id-2u;
    const float2 xy = float2((corner&1u) ? hi.x : lo.x,(corner&2u) ? hi.y : lo.y);
    return {float4(xy/float2(160.0f,90.0f)-1.0f,0.5f,1.0f),
            int4(s.a-view,s.b-view),int4(s.c-view,s.d-view),
            uint4(kind,e[2].w,e[3].y,0u),int4(cam.ab)-8,int4(cam.cd)-8};
}

static int orient(int2 a,int2 b,int2 p) {
    return (b.x-a.x)*(p.y-a.y)-(b.y-a.y)*(p.x-a.x);
}
static bool contains_point(int2 a,int2 b,int2 c,int2 p) {
    int3 d = int3(orient(a,b,p),orient(b,c,p),orient(c,a,p));
    return all(d>=0) || all(d<=0);
}
static int squared(int2 v) { return v.x*v.x+v.y*v.y; }
static bool stroke(int2 a,int2 b,int2 p,int r) {
    int2 e = b-a, f = p-a;
    int t = e.x*f.x+e.y*f.y;
    int len = squared(e);
    if (t <= 0) return squared(f) <= r*r;
    if (t >= len) return squared(p-b) <= r*r;
    int k = e.x*f.y-e.y*f.x;
    return k*k <= r*r*len;
}
static bool coverage(Varying v,int2 q) {
    int2 a = v.head.xy, b = v.head.zw, c = v.tail.xy, d = v.tail.zw;
    int r = int(v.ink.y);
    if (v.ink.x == 0u) return squared(q-a) <= r*r;
    if (v.ink.x == 1u) {
        int2 z = (q-a)*8;
        return contains_point(v.ab.xy*r,v.ab.zw*r,v.cd.xy*r,z) ||
               contains_point(v.ab.xy*r,v.cd.xy*r,v.cd.zw*r,z);
    }
    return stroke(a,b,q,r) || (v.ink.x == 3u &&
            (stroke(b,c,q,(r+1)/2) || stroke(c,d,q,1)));
}

fragment float4 recordSurface(Varying v [[stage_in]], device atomic_uint *hits [[buffer(0)]]) {
    const int2 q = int2(int(v.pixel.x),179-int(v.pixel.y));
    if (!coverage(v,q)) { discard_fragment(); return float4(0.0f); }
    atomic_fetch_add_explicit(hits+q.y*320+q.x,1u,memory_order_relaxed);
    const uint c = v.ink.z;
    return float4(float3((c>>16)&255u,(c>>8)&255u,c&255u)/255.f,1.f);
}
