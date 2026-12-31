// Last Light for D3D12, shader model 5.1. The scene in signal.metal, by hand.
// Metric world, +Y up, +Z ahead. One fullscreen triangle, one ray per pixel.
//
// Frames are built from rows here and from columns in Metal. With the axes as
// rows, mul(v,frame) goes local to world and mul(frame,v) goes world to local.
cbuffer Camera : register(b0) {
    float4 cameraEye;     // xyz metres, w seconds (+1000 rescued, +2000 night)
    float4 cameraSide;    // xyz unit right, w focal length on a 320x180 canvas
    float4 cameraUp;      // xyz unit up, w width/height of the target in 16:9 (0 is 1)
    float4 cameraForward; // xyz unit ahead, w near distance, unused
};
struct Sight {
    float4 clip : SV_Position;
    float3 direction : TEXCOORD0;
    nointerpolation float4 eye : TEXCOORD1;
};
// Draw three vertices with no buffers: (-1,-1), (3,-1), (-1,3).
Sight drawWorld(uint i : SV_VertexID) {
    float2 pos = float2(i==1u?3.f:-1.f,i==2u?3.f:-1.f);
    // The canvas always fits, with square pixels. A wider window shows more at
    // the sides, a taller one more above and below. 16:9 gives exactly 160, 90.
    float shape = cameraUp.w;
    float2 reach = float2(shape>1.f?160.f*shape:160.f,shape>0.f && shape<1.f?90.f/shape:90.f);
    Sight o;
    o.clip = float4(pos,.5f,1.f);
    o.direction = cameraForward.xyz+(pos.x*reach.x*cameraSide.xyz+pos.y*reach.y*cameraUp.xyz)/cameraSide.w;
    o.eye = cameraEye;
    return o;
}
float seaHash(float2 p) {
    float3 a=frac(p.xyx*float3(.1031f,.11369f,.13787f));
    a+=dot(a,a.yzx+19.19f);
    return frac((a.x+a.z)*a.y);
}
float seaNoise(float2 p) {
    float2 i=floor(p), f=frac(p);
    f=f*f*(3.f-2.f*f);
    return lerp(lerp(seaHash(i),seaHash(i+float2(1,0)),f.x),
                lerp(seaHash(i+float2(0,1)),seaHash(i+1.f),f.x),f.y);
}
float ridges(float2 p) {
    float n=0.f, a=.53f;
    [loop] for(int i=0;i<5;++i) {
        n+=a*seaNoise(p);
        p=float2(1.74f*p.x-1.1f*p.y,1.1f*p.x+1.74f*p.y)+7.34f;
        a*=.485f;
    }
    return n;
}
float3 seaSky(float3 rd,float3 sun,float t) {
    float glow=saturate(dot(rd,sun));
    float up=saturate(rd.y);
    float3 haze=lerp(float3(.52f,.64f,.71f),float3(1.7f,.74f,.29f),pow(glow,7.f));
    float3 air=lerp(haze,float3(.065f,.155f,.28f),1.f-exp(-up*4.8f));
    return air+float3(2.5f,1.07f,.34f)*pow(glow,97.f);
}
float3 sunset(float3 rd,float3 sun,float t) {
    float3 col=seaSky(rd,sun,t);
    float facing=saturate(dot(rd,sun));
    float2 uv=rd.xz/(max(rd.y,0.f)+.115f)*float2(1.8f,2.2f)+float2(8.f+t*.012f,3.f);
    float body=ridges(uv*.58f);
    float plume=ridges(uv*float2(1.2f,3.2f)+body*1.7f);
    float mist=body*.65f+plume*.35f+.12f*(seaNoise(uv*18.f)-.5f);
    float cover=smoothstep(.34f,.62f,mist+.18f*rd.y)*smoothstep(.01f,.20f,rd.y);
    float glow=pow(facing,9.f);
    float3 cloud=lerp(float3(.32f,.34f,.37f),float3(.041f,.072f,.106f),smoothstep(.37f,.76f,mist));
    cloud+=float3(1.25f,.50f,.145f)*glow*(.26f+1.65f*saturate(.64f-mist));
    cloud+=float3(.46f,.245f,.125f)*smoothstep(.1f,.5f,plume)*(1.f-smoothstep(.39f,.54f,mist));
    col=lerp(col,cloud,cover);
    float d=length(rd-sun);
    col+=float3(9.f,4.5f,1.55f)*(1.f-cover*.87f)/(1.f+d*d*4700.f);
    col+=float3(15.f,12.f,6.2f)*(1.f-smoothstep(.018f,.020f,d));
    return col;
}

// Four travelling deep-water waves. Each angular frequency is sqrt(g * |k|).
// Elevation uses a weak second harmonic to sharpen crests and broaden troughs.
static const float4 ocKx = float4(.208f,-.293f,.97f,-.521f);
static const float4 ocKz = float4(-.383f,-.702f,-.883f,-2.17f);
static const float4 ocAmp = float4(.411f,.233f,.118f,.068f);
static const float4 ocChop = float4(.16f,.21f,.24f,.27f);

float4 ocPhase(float2 x, float t) {
    return ocKx*x.x+ocKz*x.y+float4(.65f,4.4f,2.6f,1.91f)
           -float4(2.068f,2.732f,3.588f,4.679f)*t;
}

float ocHeight(float4 s) {
    return dot(ocAmp,s+ocChop*(s*s-.5f));
}

// Use the same radial displacement for water rays and floating objects.
// The whole reachable buoy range (under 53 m) has full-height swells.
float ocFade(float range) { return 1.f-smoothstep(54.f,116.f,range); }
float ocGap(float3 ro, float3 rd, float t, float d, float flatSpeed) {
    return ro.y+rd.y*d-ocFade(flatSpeed*d)*ocHeight(sin(ocPhase(ro.xz+rd.xz*d,t)));
}
float ocIntersect(float3 ro, float3 rd, float t, float limit) {
    float down = -rd.y;
    float flatSpeed = length(rd.xz);
    float lo = max(0.f,(ro.y-.94f)/down);
    float found = limit;
    [branch] if (lo < limit && flatSpeed*lo >= 116.f) found = min(limit,ro.y/down);
    else if (lo < limit) {
        float end = min(limit,(ro.y+.85f)/down);
        float dlo = ocGap(ro,rd,t,lo,flatSpeed);
        // Clamp each jump to a fraction of the shortest geometric wavelength.
        // At grazing angles spend the extra steps only on the remaining bracket.
        [loop] for (int j=0;j<24;++j) {
            float speed = down+.36f*ocFade(flatSpeed*lo);
            float reach = min(1.12f,dlo/speed);
            float hi = min(end,lo+max((end-lo)/float(24-j),reach));
            float dhi = ocGap(ro,rd,t,hi,flatSpeed);
            [branch] if (dhi<=0.f) {
                [loop] for (int k=0;k<3;++k) {
                    float mid = lerp(lo,hi,clamp(dlo/max(dlo-dhi,.00001f),.18f,.82f));
                    float dm = ocGap(ro,rd,t,mid,flatSpeed);
                    if (dm>0.f) { lo=mid; dlo=dm; } else { hi=mid; dhi=dm; }
                }
                found = lerp(lo,hi,saturate(dlo/max(dlo-dhi,.00001f)));
                break;
            }
            if (hi>=end) break;
            lo=hi;
            dlo=dhi;
        }
    }
    return found;
}

float2 ocWind(float2 p) {
    float h = seaNoise(p);
    return (float2(seaNoise(p+float2(.21f,0)),seaNoise(p+float2(0,.21f)))-h)/.21f;
}

// Trowbridge-Reitz distribution with height-correlated Smith masking.
float ocGlint(float a, float nh, float nl, float nv) {
    float a2 = a*a;
    float d = 1.f-(1.f-a2)*nh*nh;
    float g = nl*sqrt(a2+(1.f-a2)*nv*nv)+nv*sqrt(a2+(1.f-a2)*nl*nl);
    return .159155f*a2*nl/max(.00000001f,d*d*g);
}

float3 ocean(float3 ro, float3 rd, float t, float3 sun, float maxDist, out float hit) {
    hit = maxDist;
    float3 color = float3(0,0,0);
    [branch] if (rd.y < -.0001f) hit = ocIntersect(ro,rd,t,maxDist);
    [branch] if (hit < maxDist) {
        float2 p = ro.xz+rd.xz*hit;
        float4 phase = ocPhase(p,t);
        float4 s = sin(phase);
        float4 grad = ocAmp*cos(phase)*(1.f+2.f*ocChop*s);
        float2 slope = float2(dot(grad,ocKx),dot(grad,ocKz));
        float h = ocHeight(s);
        float crest = dot(s,float4(.23f,.26f,.27f,.24f));
        float pixel = .00115f*hit*rsqrt(max(.025f,-rd.y));
        float nearDetail = 1.f-smoothstep(.014f,.14f,pixel);

        // Short crossing waves refract around the large ones. The same advected
        // field breaks up their normals and carries the ribbons of spindrift.
        float2 q = p-.37f*slope;
        float2 drift = q+float2(-.39f,.93f)*t;
        float windField = seaNoise(drift*1.77f);
        float4 sx = float4(1.41f,-3.7f,7.8f,2.63f);
        float4 sz = float4(-3.17f,-4.6f,-6.1f,-16.41f);
        float4 a = sx*q.x+sz*q.y-float4(5.83f,7.61f,9.86f,12.77f)*t+windField*2.f;
        float4 chop = cos(a)*float4(.024f,.013f,.0062f,.0031f);
        chop *= 1.f-smoothstep(float4(.15f,.095f,.048f,.026f),float4(.52f,.33f,.19f,.091f),pixel.xxxx);
        slope += float2(dot(chop,sx),dot(chop,sz))*(.73f+.56f*windField);
        float2 shear = float2(.91f*drift.x+.41f*drift.y,.91f*drift.y-.41f*drift.x);
        float2 fine = ocWind(shear*float2(3.8f,8.9f)+.69f*windField);
        float resolve = 1.f-smoothstep(.027f,.18f,pixel);
        [branch] if (resolve>.001f) {
            fine += .59f*(1.f-smoothstep(.009f,.06f,pixel))*ocWind(shear*float2(13,29));
            fine += .31f*(1.f-smoothstep(.004f,.024f,pixel))*ocWind(drift*58.f);
        }
        fine *= resolve;
        slope += float2(fine.x*.62f-fine.y*.41f,fine.x*.28f+fine.y*.91f)*(.127f+.065f*windField);
        slope *= 1.f-smoothstep(.15f,.95f,pixel);
        float3 n = normalize(float3(-slope.x,1.f,-slope.y));

        float nv = clamp(dot(n,-rd),.015f,1.f);
        float nl = saturate(dot(n,sun));
        float3 halfWay = normalize(sun-rd);
        float nh = saturate(dot(n,halfWay));
        float vh = saturate(dot(-rd,halfWay));
        float3 reflected = reflect(rd,n);
        float exposure = smoothstep(-.46f,.45f,h);
        float horizon = smoothstep(-.07f,.16f,reflected.y);
        reflected.y = max(.009f,reflected.y);
        float3 sky = seaSky(normalize(reflected),sun,t);
        float3 deep = float3(.0028f,.016f,.025f);
        float3 scatter = float3(.009f,.111f,.108f)*(.26f+.74f*windField)*exposure;
        float forward = pow(saturate(dot(rd,sun)),8.f);
        float3 body = deep+scatter*(.27f+1.45f*nl+forward*.76f);
        float fresnel = .0204f+.9796f*pow(1.f-nv,5.f);
        color = lerp(body,sky*(.35f+.65f*horizon)*(.52f+.42f*exposure),fresnel);

        // Narrow hot solar glints and a broader shoulder for unresolved capillaries.
        float rough = .052f+.029f*windField+.074f*(1.f-nearDetail);
        float spec = ocGlint(rough,nh,nl,nv)+.19f*ocGlint(.235f,nh,nl,nv);
        spec = spec/(1.f+.041f*spec);
        float solar = .0204f+.9796f*pow(1.f-vh,5.f);
        color += float3(1.f,.493f,.144f)*spec*solar*(.23f+.81f*exposure)*smoothstep(0.f,.105f,sun.y);

        // Break only on compressed crests. The bubbles are carried downwind
        // and linger on their lee side, thinning into independent filaments.
        float foamSeed = crest+.20f*(windField-.5f)+.082f*dot(sin(a),float4(.53f,.31f,.14f,.02f));
        [branch] if (foamSeed>.26f && pixel<.45f) {
            float2 trail = shear*float2(5.2f,2.1f)+.34f*fine;
            float lip = seaNoise(trail);
            float strands = lerp(.5f,seaNoise(trail*3.38f+lip),resolve);
            float bubbles = lerp(.5f,seaNoise(drift*57.f+strands),1.f-smoothstep(.008f,.045f,pixel));
            float froth = smoothstep(.49f,.76f,foamSeed+.31f*(lip-.5f)+.29f*(strands-.5f));
            float foam = froth*smoothstep(.26f,.52f,foamSeed)*(1.f-smoothstep(.09f,.45f,pixel));
            float3 white = float3(.26f,.37f,.41f)*(.41f+.59f*bubbles)+float3(.60f,.37f,.17f)*nl;
            color = lerp(color,white,foam*(.47f+.43f*strands));
        }
    }
    return color;
}


// World-space headlands. Successive bands have independent parallax and haze.
float pineEdge(float x,float y,float scale,float salt) {
    float q=x/scale+salt;
    float i=floor(q), seed=seaHash(float2(i,salt));
    float h=scale*(1.7f+2.45f*seed);
    float edge=abs(frac(q)-.5f+.08f*(seed-.5f)*y);
    float tier=frac(y*7.8f/h+.42f*seed);
    float r=(.84f-.83f*saturate(y/h))*(.68f+.26f*tier);
    float branch=seaNoise(float2(x,y)/scale*float2(19,33));
    return min(h-y,(r-edge+.22f*(branch-.5f))*scale);
}

float3 headlands(float3 ro,float3 rd,float3 sun,float t,inout float dist) {
    float3 col=sunset(rd,sun,t);
    [branch] if (rd.y<=.68f && rd.z>=.02f) {
        [loop] for(int j=0;j<4;++j) {
            float z=j==0?690.f:j==1?325.f:j==2?169.f:140.f;
            float d=(z-ro.z)/rd.z;
            [branch] if (d<=0.f || d>=dist) continue;
            float2 p=ro.xy+rd.xy*d;
            float x=p.x/z;
            float2 st=float2(x*8.4f,37.f*j);
            float relief=ridges(st);
            float steep=abs(ridges(st*1.8f+1.6f)-.49f);
            float h=(.031f+.161f*relief+.096f*steep)*(.22f+smoothstep(.08f,.5f,abs(x+.27f)));
            if (j==1) h-=.042f;
            if (j==2) h=(.05f+.20f*relief)*smoothstep(.25f,.8f,x)-.025f;
            if (j==3) h=(.028f+.25f*relief)*smoothstep(.41f,.77f,-x)-.045f;
            h+=.012f*ridges(st*41.f);
            [branch] if (h<.002f) continue;
            float height=h*z;
            float size=min(1.65f,z*.012f);
            float trees=-1.f;
            [branch] if (h>.01f) trees=pineEdge(p.x,p.y-height,size,21.f*j+5.2f);
            float skyline=max(height-p.y,trees);
            [branch] if (skyline<0.f || p.y<-.45f) continue;
            float2 detail=float2(p.x+.31f*p.y,p.y);
            float rock=ridges(detail*float2(.61f,.21f));
            float fold=seaNoise(detail*float2(2.3f,.7f));
            float slope=saturate((height-p.y)/max(.05f,height));
            float foliage=1.f-smoothstep(.07f,.40f,slope-.48f*(rock-.43f));
            float3 stone=float3(.066f,.071f,.08f)*(.32f+rock*rock*2.f+fold*.3f);
            float3 forest=lerp(float3(.008f,.018f,.022f),float3(.045f,.093f,.059f),fold*rock);
            float3 base=lerp(stone,forest,foliage);
            float haze=1.f-exp(-d*.00127f);
            float lite=pow(saturate(dot(sun,rd)),10.f);
            float3 air=lerp(float3(.39f,.50f,.61f),float3(1.36f,.65f,.29f),lite);
            float bank=ridges(float2(p.x*.069f,p.y*.23f));
            col=lerp(base,air,haze*(.74f+.48f*bank))+air*.11f*exp(-max(p.y,0.f)*.12f)*bank;
            dist=d;
        }
    }
    return col;
}

// Tapered tower, gallery and lantern sit on a fractured outcrop.
float2 cape(float3 p) {
    float2 xz=p.xz;
    float rim=length(xz*float2(.98f,1.24f));
    float rock=max(rim-13.f+max(0.f,p.y)*.82f,p.y-8.2f);
    [branch] if (rock<3.8f) {
        float lump=ridges(float2(xz.x*.65f+p.y*.17f,xz.y*.37f+p.y*.24f));
        rock+=1.83f*(lump-.49f);
    }
    float r=length(xz);
    float body=max(r-2.42f+.050f*p.y,abs(p.y-14.8f)-7.4f);
    float deck=max(r-2.08f,abs(p.y-22.2f)-.33f);
    float glass=max(r-1.22f,abs(p.y-23.54f)-1.08f);
    float roof=max(r-1.68f+(p.y-24.53f)*1.7f,abs(p.y-25.02f)-.52f);
    float mast=max(r-.081f,abs(p.y-26.35f)-1.32f);
    float tower=min(min(body,deck),min(roof,mast));
    float2 result=rock<tower ? float2(rock,1.f):float2(tower,2.f);
    if (glass<result.x) result=float2(glass,3.f);
    return result;
}
float2 buoy(float3 p) {
    float r=length(p.xz);
    float ring=length(float2(r-.505f,p.y-.105f))-.194f;
    float foot=max(r-.538f-.21f*min(p.y,0.f),abs(p.y+.32f)-.61f);
    float column=max(r-.31f+.069f*p.y,abs(p.y-.81f)-.56f);
    float cap=min(max(r-.29f,abs(p.y-1.38f)-.046f),max(r-.22f,abs(p.y-1.78f)-.036f));
    float cage=max(length(abs(p.xz)-.153f)-.017f,abs(p.y-1.57f)-.22f);
    float light=max(r-.151f,abs(p.y-1.56f)-.16f);
    float hull=min(min(ring,foot),column);
    float metal=min(cap,cage);
    float2 value=hull<metal?float2(hull,4.f):float2(metal,5.f);
    if (light<value.x) value=float2(light,6.f);
    return value;
}
// Analytic wave tangent frame, shared by the hull, lantern and local wash.
float3x3 ocBuoyFrame(float4 phase) {
    float4 G=ocAmp*cos(phase)*(1.f+2.f*ocChop*sin(phase));
    float2 slope=float2(dot(G,ocKx),dot(G,ocKz));
    float3 up=normalize(float3(-slope.x,1.f,-slope.y));
    float3 side=normalize(float3(1,slope.x,0));
    return float3x3(side,up,cross(side,up));
}

float3 ocWash(float3 water,float3 w,float3 center,float3x3 frame,float t,float range,float3 sun) {
    float2 off=w.xz-center.xz;
    [branch] if(dot(off,off)<=19.f) {
        float3 local=mul(frame,w-center);
        float gap=max(0.f,buoy(local).x);
        float2 current=float2(.31f,-.951f);
        float2 flow=float2(dot(off,float2(-current.y,current.x)),dot(off,current));
        float2 st=flow-float2(0,.70f*t);
        float eddy=seaNoise(st*float2(3.6f,2.35f));
        float snarl=seaNoise(st*float2(8.5f,4.6f)+eddy*2.2f);
        float breakup=seaNoise(st*float2(21,12)+1.8f*snarl);
        float small=1.f-smoothstep(6.f,24.f,range);
        float fizz=lerp(.5f,seaNoise(st*58.f+breakup),small);
        float run=max(0.f,flow.y);
        float arc=abs(flow.x)-(.52f+.19f*run)+.23f*(eddy-.5f);
        float tail=exp(-arc*arc/(.027f+.041f*run)-run*1.13f)*smoothstep(.08f,.64f,run);
        float impact=saturate(.53f-.69f*flow.y+2.3f*local.y);
        float apron=exp(-gap*(5.8f-2.2f*impact))*(.22f+.76f*impact);
        float strength=apron+.53f*tail;
        float foam=smoothstep(.14f,.85f,strength*(.35f+.98f*snarl+.77f*breakup));
        float shade=1.f-.78f*exp(-gap*3.3f);
        water*=shade;
        float3 churn=float3(.014f,.122f,.136f)*strength*(.35f+.65f*eddy);
        float3 white=float3(.27f,.39f,.43f)*(.40f+.55f*fizz)+float3(.36f,.19f,.07f)*saturate(sun.y*5.f);
        water=lerp(water+churn,white,foam*(.44f+.46f*breakup));
    }
    return water;
}

// Near shore. Trace a 3D rock shelf and a stand of uneven, wind-bent conifers.
// The branch fields use progressively finer detail as their footprint grows.
float forestFloor(float2 p) {
    return 7.4f-.52f*length(p*float2(.92f,1.14f))+2.7f*(seaNoise(.33f*p)-.57f);
}
float2 groveField(float3 p,float time,float detail) {
    float z=forestFloor(p.xz);
    float2 g=p.xz/2.4f;
    float2 cell=floor(g);
    float2 salt=cell+float2(11.3f,3.7f);
    float u=seaHash(salt);
    float2 base=(cell+.5f+.27f*(float2(u,seaHash(cell+.42f))-.5f))*2.4f;
    float ground=forestFloor(base);
    float height=2.25f+6.8f*seaHash(cell+71.f);
    float h=(p.y-ground)/height;
    float2 b=p.xz-base;
    b.x+=h*(.28f*u+.083f*sin(time*1.8f+cell.x*1.3f+cell.y));
    float k=length(b);
    float a=atan2(b.y,b.x);
    float canopy=seaNoise(float2(p.y*4.f,a*4.f)+cell*3.f);
    float needles=seaNoise(p.xz*9.3f+p.y*16.f);
    float tier=frac(h*11.f+u+.53f*canopy+.094f*sin(a*5.f));
    float width=min(.99f,1.35f*saturate(1.f-h))*(.28f+.49f*tier+.53f*canopy+.79f*detail*(needles-.48f));
    width*=smoothstep(.06f,.28f,h+canopy*.102f);
    float evergreen=max(k-width,max((h-1.f)*height,(.074f-h)*height));
    evergreen=min(evergreen,max(k-.075f,max((h-.74f)*height,-p.y+ground-.85f)));
    evergreen=max(evergreen,.7f-ground);
    float2 vein=p.xz+p.y*float2(.21f,.45f);
    float rock=p.y-z+.74f*(seaNoise(vein*1.82f)-.5f)+.15f*(seaNoise(vein*9.f)-.5f);
    // Bound steps at the next cell when a neighboring tree may be taller.
    float margin=max(0.f,length(p.xz*float2(.92f,1.14f))-15.5f);
    float stepCap=.41f+margin*.6f+max(0.f,p.y-z-11.f)*.5f;
    float d=min(rock,evergreen);
    return float2(min(d,stepCap),rock<=evergreen?0.f:1.f);
}

float3 island(float3 ro,float3 rd,float3 sun,float t,float3 bg,inout float dist) {
    float3 eye=ro-float3(42,0,54);
    float3 inv=1.f/(rd+1e-7f);
    float3 a=(float3(-18,-.89f,-15)-eye)*inv;
    float3 b=(float3(18,19,15)-eye)*inv;
    float3 n=min(a,b), f=max(a,b);
    float lo=max(max(n.x,n.y),max(n.z,0.f));
    float hi=min(min(f.x,f.y),min(f.z,dist));
    float3 result=bg;
    float detail=1.f-smoothstep(26.f,68.f,lo);
    [loop] for (int i=0;i<88;i++) {
        if(lo>=hi) break;
        float3 p=eye+rd*lo;
        float2 info=groveField(p,t,detail);
        [branch] if(info.x<.009f+.00046f*lo) {
            float2 e=float2(.012f+.00054f*lo,0);
            float3 normal=normalize(float3(groveField(p+e.xyy,t,detail).x-info.x,
                                groveField(p+e.yxy,t,detail).x-info.x,groveField(p+e.yyx,t,detail).x-info.x)+1e-6f);
            float light=saturate(dot(normal,sun));
            float cover=groveField(p+sun*.47f,t,detail).x;
            float key=.08f+.92f*smoothstep(.02f,.36f,cover);
            float2 mapping=p.xz+p.y*float2(.31f,.68f);
            float moss=ridges(mapping*1.7f);
            float crack=seaNoise(mapping*16.f);
            float3 stone=lerp(float3(.024f,.029f,.034f),float3(.145f,.142f,.125f),moss*crack);
            stone=lerp(stone,float3(.05f,.082f,.014f),smoothstep(.52f,.78f,moss)*saturate(normal.y*2.f)*smoothstep(.1f,2.f,p.y));
            float3 pine=lerp(float3(.008f,.018f,.021f),float3(.071f,.122f,.066f),crack*moss*1.52f);
            float3 col=lerp(stone,pine,info.y);
            float open=saturate(.22f+(p.y-forestFloor(p.xz))*.18f+.39f*normal.y);
            col*=float3(.31f,.42f,.51f)*open + key*(.14f+light)*float3(3.1f,1.42f,.45f);
            col+=float3(.64f,.36f,.17f)*pow(saturate(dot(normal,normalize(sun-rd))),17.f)*key*(1.f-info.y);
            col+=float3(.16f,.22f,.29f)*exp(-5.f*abs(p.y))*crack;
            dist=lo;
            result=lerp(col,float3(.245f,.305f,.393f),1.f-exp(-lo*.00185f));
            break;
        }
        lo+=max(.034f,info.x*.76f);
    }
    return result;
}


// Both sides of ?: run in HLSL, so choose the distance field with a branch.
float2 mapObject(float3 p,bool marker) {
    [branch] if(marker) return buoy(p);
    else return cape(p);
}
float3 lightColor(bool lit) {
    return lit?float3(.026f,.79f,.32f):float3(1.f,.085f,.007f);
}
float3 objects(float3 ro,float3 rd,float t,float3 sun,float3 bg,bool marker,bool lit,
               float3 center, float3x3 frame, inout float dist) {
    float3 rel=ro-center;
    float bound=marker?1.48f:18.7f;
    float3 q=rel-frame[1]*(marker?.42f:10.5f);
    float b=dot(rd,q), k=b*b-dot(q,q)+bound*bound;
    float3 result=bg;
    [branch] if(k>0.f && b<0.f) {
        float3 localEye=mul(frame,rel), localRay=mul(frame,rd);
        float march=max(.01f,-b-sqrt(k));
        float limit=min(dist,-b+sqrt(k));
        float3 p=localEye;
        float id=0.f;
        [loop] for(int i=0;i<76;++i) {
            if(march>=limit) break;
            p=localEye+localRay*march;
            float2 object=mapObject(p,marker);
            if(object.x<max(.001f,march*.00031f)) { id=object.y; break; }
            march+=object.x*(marker?.88f:.66f);
        }
        [branch] if(id!=0.f) {
            dist=march;
            float2 e=float2(marker?.002f:.026f,0);
            float3 n=normalize(float3(mapObject(p+e.xyy,marker).x-mapObject(p-e.xyy,marker).x,
                                      mapObject(p+e.yxy,marker).x-mapObject(p-e.yxy,marker).x,
                                      mapObject(p+e.yyx,marker).x-mapObject(p-e.yyx,marker).x));
            n=mul(n,frame);
            float2 uv=float2(atan2(p.z,p.x),p.y);
            float stain=ridges(uv*float2(16,3));
            float grain=seaNoise(p.xy*144.f+p.z*31.f);
            [branch] if(id==3.f) {
                result=float3(2.4f,1.04f,.33f)*(.5f+.5f*step(.08f,frac(uv.x*1.9f)));
            } else if(id==6.f) {
                result=lightColor(lit)*(lit?9.f:3.4f)*(.77f+.23f*cos(p.y*315.f));
            } else {
                float3 albedo=float3(.032f,.046f,.053f); // id 5
                [branch] if(id==1.f) {
                    float fissure=ridges(p.xz*1.71f+p.y*float2(.64f,.23f));
                    albedo=lerp(float3(.025f,.033f,.039f),float3(.17f,.143f,.117f),fissure*fissure);
                    albedo*=.30f+1.2f*stain;
                    if(n.y>.5f && p.y>2.9f) albedo*=float3(.63f,1.04f,.38f);
                } else if(id==2.f) {
                    bool band=(p.y>15.0f && p.y<17.96f) || p.y>21.65f;
                    albedo=band?float3(.42f,.031f,.009f):float3(.86f,.82f,.68f);
                    if (abs(p.x)<.31f && frac(p.y/3.f)<.33f) albedo*=.11f;
                    albedo*=.59f+.57f*stain;
                } else if(id==4.f) {
                    albedo=float3(.97f,.125f,.008f);
                    if((p.y>.88f && p.y<1.07f) || (p.y>.48f && p.y<.59f)) albedo=float3(.91f,.78f,.48f);
                    if(p.y<.23f || (p.y>.63f && p.y<.66f)) albedo=float3(.037f,.043f,.045f);
                    albedo*=.41f+.75f*stain+.24f*grain;
                    if (stain+.13f*grain<.31f) albedo=float3(.16f,.056f,.014f);
                    if (p.y<.135f) albedo=float3(.007f,.011f,.014f)*(.82f+.28f*stain);
                }
                float diffuse=saturate(dot(n,sun));
                float fresnel=pow(1.f-saturate(dot(n,-rd)),4.f);
                float spec=pow(saturate(dot(n,normalize(sun-rd))),marker?95.f:23.f);
                float3 col=albedo*(float3(.26f,.343f,.42f)*(.65f+.32f*n.y)+float3(2.6f,1.13f,.48f)*diffuse);
                col+=float3(1.9f,.77f,.34f)*spec+float3(.19f,.22f,.27f)*fresnel;
                if(marker) col+=lightColor(lit)*exp(-length(p-float3(0,1.56f,0))*4.2f)*(lit?.59f:.23f);
                result=lerp(col,float3(.43f,.47f,.49f),1.f-exp(-dist*.00144f));
            }
        }
    }
    return result;
}
float3 halo(float3 ro,float3 rd,float3 at,float limit,float radius,float3 color) {
    float3 v=at-ro;
    float d=dot(rd,v);
    float fall=length(v-rd*d)/radius;
    float glow=.55f*exp(-fall*fall*1.32f)+.065f*exp(-fall*.64f);
    return d<0.f || d>limit+radius*2.f ? float3(0,0,0) : color*glow;
}

// Sky and moon are world locked, including when the player turns around.
float3 moonlight(float3 ray,float3 moon,float t) {
    float altitude=max(0.f,ray.y);
    float3 col=lerp(float3(.036f,.060f,.112f),float3(.0013f,.0034f,.014f),1.f-exp(-altitude*7.6f));
    float2 uv=float2(atan2(ray.x,ray.z),asin(clamp(ray.y,-1.f,1.f)));
    float2 cell=uv*210.f;
    float star=seaHash(floor(cell));
    float2 dx=frac(cell)-.5f;
    float size=exp(-dot(dx,dx)*66.f);
    col+=smoothstep(.991f,1.f,star)*size*float3(.86f,.91f,1.f)*smoothstep(.04f,.41f,altitude);
    float2 field=ray.xz/(.18f+altitude)*float2(2.5f,5.f)+t*.015f;
    float cloud=ridges(field+2.1f*ridges(field*.38f));
    float cover=smoothstep(.42f,.76f,cloud);
    float d=length(ray-moon);
    float disk=1.f-smoothstep(.024f,.026f,d);
    col=lerp(col,float3(.0034f,.008f,.020f),cover);
    col+=float3(.21f,.38f,.68f)*(1.f-.84f*cover)/(1.f+370.f*d*d);
    col+=float3(.84f,.87f,1.f)*disk*(1.7f+.7f*seaNoise(uv*115.f))*(1.f-.81f*cover);
    return col;
}

// Single scattering in a swept, finite beam. Clip the view ray to a
// bounding cylinder first, then to the closest surface and the light's range.
float3 seaMist(float3 ro,float3 rd,float3 lamp,float3 axis,float stop,float t) {
    float3 v=ro-lamp;
    float dotAxis=dot(rd,axis);
    float3 side=rd-axis*dotAxis;
    float proj=dot(v,axis);
    float3 delta=v-axis*proj;
    float a=dot(side,side);
    float b=dot(side,delta);
    float c=dot(delta,delta)-15.f*15.f;
    float disc=b*b-a*c;
    float3 mist=float3(0,0,0);
    [branch] if(disc>0.f && max(proj,proj+stop*dotAxis)>=0.f) {
        float root=sqrt(disc);
        float lo=max(0.f,(-b-root)/max(a,.00001f));
        float hi=min(stop,(-b+root)/max(a,.00001f));
        [branch] if(hi>lo) {
            float stepLength=(hi-lo)*.1f, light=0.f;
            [loop] for(int i=0;i<10;++i) {
                float z=lo+(float(i)+.5f)*stepLength;
                float u=proj+dotAxis*z;
                [branch] if(u<=0.f || u>=148.f) continue;
                float3 offset=delta+z*side;
                float radius=.98f+.093f*u;
                float width=dot(offset,offset)/(radius*radius);
                [branch] if(width>1.f) continue;
                float3 w=ro+rd*z;
                float haze=.52f+.48f*seaNoise(w.xz*.17f+w.y*.13f+t*.19f);
                float scatter=exp(-3.7f*width)*(1.f-smoothstep(.74f,1.f,width));
                light+=haze*scatter*(1.f-smoothstep(94.f,148.f,u))/(1.f+u*u*.00066f);
            }
            mist=float3(1.f,.73f,.38f)*light*stepLength*(.079f+.14f*pow(saturate(-dotAxis),5.f));
        }
    }
    return mist;
}

float4 shadeWorld(Sight pixel) : SV_Target0 {
    float3 ro=pixel.eye.xyz, rd=normalize(pixel.direction);
    bool night=pixel.eye.w>=2000.f;
    float seconds=pixel.eye.w-(night?2000.f:0.f);
    bool lit=seconds>=1000.f;
    float t=lit?seconds-1000.f:seconds;
    float3 sun=normalize(float3(-.27f,night?.218f:.105f,1.f));
    float3 tower=float3(30.f,0,96.f);
    float2 anchor=float2(6,33);
    float4 phase=ocPhase(anchor,t);
    float3 buoyPos=float3(anchor.x,ocHeight(sin(phase))*ocFade(length(anchor-ro.xz)),anchor.y);
    float3x3 buoyFrame=ocBuoyFrame(phase);
    float3 signalPos=buoyPos+1.56f*buoyFrame[1];
    float3 lamp=tower+float3(0,23.58f,0);
    float flash=.7f+3.f*pow(saturate(cos(t*2.66f)),19.f);
    float3 lampColor=lightColor(lit)*(lit?3.4f:1.f+.35f*cos(t*5.7f));
    float d=2000.f;
    // Every play-space position is at least 84 m from the far planes.
    // Downward rays hit water first. Omit all distant terrain and cloud work.
    // This must stay a branch: headlands also writes d.
    float3 col=float3(0,0,0);
    [branch] if(rd.y>=-.048f) col=headlands(ro,rd,sun,t,d);
    col=island(ro,rd,sun,t,col,d);
    col=objects(ro,rd,t,sun,col,false,lit,tower,float3x3(1,0,0,0,1,0,0,0,1),d);
    col=objects(ro,rd,t,sun,col,true,lit,buoyPos,buoyFrame,d);
    float sweep=t*.81f-1.33f;
    float3 axis=normalize(float3(sin(sweep),-.163f,-cos(sweep)));
    [branch] if (night) {
        flash=1.f+2.f*pow(saturate(dot(normalize(ro-lamp),axis)),90.f);
        [branch] if (d>=1999.f) col=moonlight(rd,sun,t);
        else {
            float3 position=ro+rd*d;
            float3 toLamp=position-lamp;
            float beam=pow(saturate(dot(normalize(toLamp),axis)),360.f);
            float range=1.f-smoothstep(94.f,148.f,length(toLamp));
            col*=float3(.032f,.084f,.18f)+float3(2.f,1.52f,.84f)*beam*range;
            col+=float3(.65f,.37f,.12f)*exp(-length(toLamp)*.43f);
            col+=lampColor*.095f*exp(-length(position-signalPos)*2.13f);
        }
    }
    float hit;
    float3 water=ocean(ro,rd,t,sun,d,hit);
    [branch] if (hit<d) {
        d=hit;
        float3 w=ro+rd*hit;
        [branch] if(night) {
            float luma=dot(water,float3(.29f,.58f,.13f));
            water=.02f*water+float3(.064f,.121f,.225f)*luma;
            float3 v=w-lamp;
            float beam=pow(saturate(dot(normalize(v),axis)),340.f);
            water+=float3(.38f,.22f,.09f)*beam*(1.f-smoothstep(94.f,148.f,length(v)))*seaNoise(w.xz*5.f+t);
        }
        float2 offset=w.xz-anchor;
        float2 drift=offset+float2(-.39f,.93f)*t;
        float wake=seaNoise(drift*float2(4.4f,8.3f));
        float3 from=normalize(signalPos-w);
        float2 reflected=from.xz-rd.xz;
        float rim=length(offset);
        float shine=exp(-abs(reflected.x+.22f*(wake-.5f))*13.f-abs(reflected.y)*2.8f);
        water+=lampColor*shine*(.02f+1.27f*pow(wake,3.f))*saturate(1.f-rim/9.f);
        water=ocWash(water,w,buoyPos,buoyFrame,t,hit,sun);
        float2 reflectTower=normalize(lamp-w).xz-rd.xz;
        float flicker=lerp(.5f,seaNoise(drift*float2(18.f,33.f)),1.f-smoothstep(7.f,34.f,hit));
        float lantern=exp(-abs(reflectTower.x+.31f*(wake-.5f)+.22f*(flicker-.5f))*46.f);
        water+=float3(.54f,.27f,.09f)*(night?2.8f:1.f)*flash*lantern*wake*wake*flicker*step(.18f,rd.z);
        float2 toward=normalize(float2(42,54)-w.xz);
        float shelter=smoothstep(.78f,.97f,dot(toward,normalize(rd.xz))+.07f*(wake-.5f));
        water=lerp(water,water*float3(.24f,.39f,.43f),shelter*.90f);
        float3 far=float3(.029f,.046f,.087f);
        if(!night) far=seaSky(float3(rd.x,.01f,rd.z),sun,t);
        col=lerp(water,far,1.f-exp(-min(d,750.f)*.0021f));
    }
    [branch] if(night) col+=seaMist(ro,rd,lamp,axis,d,t);
    col+=halo(ro,rd,lamp,d,2.5f,float3(1.7f,.7f,.14f)*flash);
    col+=halo(ro,rd,signalPos,d,.35f,lampColor);
    col*=1.f-.29f*(1.f-abs(rd.z));
    col*=.89f;
    col=saturate((col*(2.51f*col+.03f))/(col*(2.43f*col+.59f)+.14f));
    col=pow(col,.454545f)+(seaHash(pixel.clip.xy)-.5f)*.009f;
    return float4(col,1);
}
