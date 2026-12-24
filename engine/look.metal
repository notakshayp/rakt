#include <metal_stdlib>
using namespace metal;

vertex float4 lookCover(uint i [[vertex_id]]) {
    float2 xy = float2((i << 1u) & 2u, i & 2u);
    return float4(xy * 2.0f - 1.0f, 0.0f, 1.0f);
}

static float3 swatch(uint c) {
    return float3((c >> 16u) & 255u, (c >> 8u) & 255u, c & 255u) / 255.0f;
}

static uint2 adjacent(uint2 p, int2 shift, uint2 size) {
    return uint2(clamp(int2(p) + shift, int2(0), int2(size)-1));
}

static float3 normalAt(device const uint *row) {
    return float3(as_type<float>(row[1]), as_type<float>(row[2]), as_type<float>(row[3]));
}

static bool lineAt(device const uint *row, device const uint *fields, uint2 p, uint width, float depthDelta) {
    device const uint *other = fields + 12u*(p.y*width+p.x);
    float3 delta = normalAt(row) - normalAt(other);
    return row[4] != other[4] || abs(as_type<float>(row[0])-as_type<float>(other[0])) > depthDelta ||
           dot(delta,delta) > 0.3f;
}

// Each pass begins with at most one spatial operation or colour blend.
// The remaining operations read the current register and auxiliary fields.
fragment float4 lookPass(float4 pos [[position]],
                         texture2d<float,access::read> base [[texture(0)]],
                         texture2d<float,access::read> extra [[texture(1)]],
                         constant uint *settings [[buffer(0)]],
                         device const uint *fields [[buffer(1)]]) {
    uint2 p = uint2(pos.xy);
    uint2 size = uint2(base.get_width(),base.get_height());
    uint index = p.y*size.x+p.x;
    device const uint *row = fields + 12u*index;
    float depth = as_type<float>(row[0]);
    float3 color = base.read(p).rgb;
    for (uint j=0; j<settings[0]; ++j) {
        constant uint *op = settings + 4u + 8u*j;
        uint kind = op[0];
        float weight = as_type<float>(op[1]);
        float threshold = as_type<float>(op[2]);
        int radius = int(op[3]);
        float3 low = swatch(op[4]);
        float3 mid = swatch(op[5]);
        float3 high = swatch(op[6]);
        float3 next = color;
        if (kind == 1 && row[4] != 0u) {
            float light = dot(normalAt(row),float3(0.38f,0.75f,-0.45f));
            next *= light < 0.15f ? low : (light < threshold ? mid : high);
        } else if (kind == 2) {
            float3 a = mix(low,mid,color*2.0f);
            float3 b = mix(mid,high,color*2.0f-1.0f);
            next = select(select(a,b,color>=0.5f),high+(color-1.0f),color>=1.0f);
        } else if (kind == 3) {
            uint k = ((index & 65535u)*25173u+(settings[1] & 65535u)*13849u+27183u) & 65535u;
            next += (float(k)/65535.0f-0.5f)*0.25f;
        } else if (kind == 4) {
            next = mix(color,high,depth/(depth+max(0.01f,threshold)));
        } else if (kind == 5) {
            next *= 4.0f;
        } else if (kind == 6 && settings[2] == 0u) {
            int2 flow = int2(row[5],row[6])-4096;
            uint2 q = adjacent(p,flow,size);
            device const uint *prev = fields + 12u*(q.y*size.x+q.x);
            next = float3(as_type<float>(prev[8]),as_type<float>(prev[9]),as_type<float>(prev[10]));
        } else if (kind >= 7 && kind <= 10) {
            uint2 a = adjacent(p,int2(-radius,0),size);
            uint2 b = adjacent(p,int2(radius,0),size);
            uint2 c = adjacent(p,int2(0,-radius),size);
            uint2 d = adjacent(p,int2(0,radius),size);
            if (kind == 7) {
                if (lineAt(row,fields,a,size.x,threshold) || lineAt(row,fields,b,size.x,threshold) ||
                    lineAt(row,fields,c,size.x,threshold) || lineAt(row,fields,d,size.x,threshold)) next = low;
            } else if (kind == 10) {
                bool left = p.x < size.x/2u;
                next = float3(base.read(left ? a : b).r,color.g,base.read(left ? b : a).b);
            } else {
                float3 sum = (base.read(a).rgb+base.read(b).rgb)+(base.read(c).rgb+base.read(d).rgb);
                if (kind == 9) next = mix(color,sum*0.25f,min(1.0f,abs(depth-threshold)*0.25f));
                else next += max(float3(0.0f),sum*0.25f-threshold);
            }
        } else if (kind == 11) {
            next = extra.read(p).rgb;
        }
        color = clamp(mix(color,next,weight),float3(0.0f),float3(65504.0f));
    }
    return float4(color,1.0f);
}
