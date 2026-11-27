// grainSize > 0. stretch >= 1 elongates the grain without duplicating follicles.
// h is signed microrelief in world units; press is a compression mask.
struct LeatherGrain { float h; float follicle; float press; float grain; };
LeatherGrain leatherGrain(vec2 p,float grainSize,float stretch){
    vec2 q=p/(grainSize*vec2(stretch,1.));
    vec3 c=voronoi2(q,.74);
    float boundary=smoothstep(.008,.11,c.x);
    float follicle=0.;
    vec2 b=floor(q);
    for(int k=0;k<4;k++){
        vec2 cell=b+vec2(float(k%2),float(k/2))-step(fract(q),vec2(.5));
        vec2 seed=hash22(cell+7.);
        vec2 x=q-cell-(.24+.52*seed);
        float a=seed.x*TAU;
        x=rot2(a)*x;
        float d=min(length(x),min(length(x-vec2(.13,.03)),length(x+vec2(.12,-.04))));
        follicle=max(follicle,(1.-smoothstep(.023,.072,d))*step(.54,seed.y));
    }
    float press=1.-smoothstep(.015,.046,abs(abs(p.x+.15*p.y)-.51));
    return LeatherGrain(grainSize*.070*(boundary-.6*follicle)*(1.-.8*press),follicle,press,boundary);
}
