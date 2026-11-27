// A finite tapered helix. radius, pitch, gauge > 0; gauge <= .18 * radius.
// Refines a closest-point estimate on each nearby turn, then compares both
// end caps. The vertical metric flattens the rope without opening the seams.
struct RopeCoil { float d; float turn; float contact; float stripe; };
vec3 ropeCoilCenter(float t, float radius, float pitch) {
    float a = TAU*t, r = radius*(1.-.091*t);
    return vec3(cos(a)*r,.055+t*pitch,sin(a)*r);
}

float ropeCoilDistance(vec3 p, float t, float radius, float pitch, float gauge) {
    vec3 delta = (p-ropeCoilCenter(t,radius,pitch))/vec3(1.,.84,1.);
    return length(delta)-gauge*(1.-.087*t);
}

RopeCoil ropeCoil(vec3 p,float radius,float pitch,float gauge){
    const float end = 3.13;
    float r = length(p.xz);
    float lower = radius*(1.-.091*end)-gauge-r;
    float upper = r-radius-gauge;
    float outside = max(max(lower,upper),max(-p.y-gauge,p.y-.055-end*pitch-gauge));
    if(outside > .045) return RopeCoil(outside,0.,0.,0.);

    float a = atan(p.z,p.x+1e-8)/TAU;
    float d0 = ropeCoilDistance(p,0.,radius,pitch,gauge);
    float d1 = ropeCoilDistance(p,end,radius,pitch,gauge);
    float best = min(d0,d1);
    float nearestTurn = d0 < d1 ? 0. : end;
    vec3 scale = vec3(1.,.84,1.);
    float radialRate = -.091*radius;
    for(int turn=-1;turn<=4;turn++){
        float initial = float(turn)+a;
        if(initial < -.10 || initial > end+.10) continue;
        float t = clamp(initial,0.,end);
        for(int k=0;k<3;k++){
            vec2 e = vec2(cos(TAU*t),sin(TAU*t));
            vec2 orthogonal = vec2(-e.y,e.x);
            float tr = radius+radialRate*t;
            vec2 velocity = radialRate*e+TAU*tr*orthogonal;
            vec2 acceleration = 2.*TAU*radialRate*orthogonal-TAU*TAU*tr*e;
            vec3 delta = (ropeCoilCenter(t,radius,pitch)-p)/scale;
            vec3 du = vec3(velocity.x,pitch,velocity.y)/scale;
            vec3 ddu = vec3(acceleration.x,0.,acceleration.y);
            float hessian = max(dot(du,du)+dot(delta,ddu),.25*dot(du,du));
            t = clamp(t-clamp(dot(delta,du)/hessian,-.08,.08),0.,end);
        }
        float d = ropeCoilDistance(p,t,radius,pitch,gauge);
        if(d<best){best=d;nearestTurn=t;}
    }
    return RopeCoil(.69*best,nearestTurn,1.-smoothstep(.01,.05,abs(p.y-.055)),
                    .5+.5*cos(29.*r+7.*p.y));
}
