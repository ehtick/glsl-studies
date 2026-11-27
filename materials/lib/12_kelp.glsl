// One thin blade along z with paired air bladders near the strongly bonded vein.
// span is half-width and half-length; ruffle and tear are in [0,1].
struct KelpRibbon { float d; float vein; float edge; float bladder; };
KelpRibbon kelpRibbon(vec3 p,vec2 span,float ruffle,float tear){
    float t=sat(.5+.5*p.z/span.y);
    float spine=.20*sin(t*TAU-.7);
    float x=p.x-spine;
    float envelope=pow(max(sin(PI*t),0.),.68);
    float edgePhase=.5+.5*sin(44.*p.z+6.*x);
    float loss=tear*smoothstep(.68,.95,vnoise(vec2(9.*p.z,sign(x)*1.4)));
    float w=span.x*envelope*(1.+ruffle*.13*sin(31.*p.z)-.29*loss);
    float edge=sat(abs(x)/max(w,.002));
    float y=.055+.16*t*t+.021*sin(7.*p.z)+ruffle*.033*edge*edge*(2.*edgePhase-1.);
    float vein=exp(-abs(x)*65.);
    float leaf=max(abs(p.y-y)-(.004+.007*vein),max(abs(x)-w,abs(p.z)-span.y));
    float bladder=1e3;
    for(int i=0;i<4;i++){
        float z=-span.y*.40+span.y*.36*float(i);
        float s=.5+.5*z/span.y;
        float dx=.078*(i%2==0?1.:-1.);
        vec3 c=vec3(.20*sin(s*TAU-.7)+dx,.072+.16*s*s+.021*sin(7.*z),z);
        bladder=min(bladder,(length((p-c)/vec3(.041,.036,.065))-1.)*.036);
    }
    return KelpRibbon(smin(leaf,bladder,.022)*.51,vein,edge,step(bladder,leaf));
}
