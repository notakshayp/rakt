// Mirrors the independent CPU reference in temporal.blood. The first float4
// gives current and previous unjittered shifts for the fence and wall.
RaktHit gameSample(float2 pixel, constant float4 *scene) {
    float4 shifts = scene[0];
    float4 options = scene[1];
    if (options.y > 0.f) {
        // Flat diagnostic surface isolates disocclusion and invalid motion.
        return {float3(.25f),options.y,float2(options.x,0.f),options.z,1.f,options.w};
    }
    float scale = options.x;
    float2 p = pixel/scale;
    float u = fract((p.x-shifts.x)/63.f)*63.f;
    float2 front = float2((shifts.x-shifts.z)*scale,0.f);
    float2 back = float2((shifts.y-shifts.w)*scale,0.f);
    bool rail = (p.y >= 9.3f && p.y < 9.9f) || (p.y >= 38.1f && p.y < 38.7f);
    if (rail || fmod(u,7.f) < .75f) return {float3(.04f),4.f,front,4.f,2.f,1.f};
    if (u >= 21.f && u < 30.f) return {float3(.09f),4.f,front,4.f,3.f,1.f};
    float x = p.x-shifts.y;
    float slope = abs(fract(x/38.f)*2.f-1.f);
    float brick = fract((x+5.5f*floor(p.y/6.f))/11.f) < .5f ? .10f : 0.f;
    float wall = .42f+.25f*slope+brick;
    if (u >= 42.75f && u < 49.f && p.y > 9.9f && p.y < 38.1f) {
        return {float3(.5f*wall+.05f),4.f,front,4.f,4.f,.5f};
    }
    return {float3(wall),12.f,back,12.f,1.f,1.f};
}
