// Golden-angle arrangement evaluated as the union of complete, finite leaves.
// leaves is clamped to [1,19], spread > 0, curl in [0,1].
struct Rosette { float d; float along; float leaf; float rim; };
Rosette succulentRosette(vec3 p,float spread,float curl,int leaves){
    vec3 q=p/spread;
    Rosette best=Rosette(1e3,0.,0.,0.);
    for(int i=0;i<19;i++){
        if(i>=clamp(leaves,1,19))break;
        float j=float(i), s=j/18.;
        float angle=j*2.39996323;
        vec2 xy=rot2(-angle)*q.xz;
        float extent=.22+.67*s;
        float t=sat((xy.x-.036)/extent);
        float w=(.094+.122*s)*pow(max(sin(PI*t),0.),.70)+.025;
        float y=.13+(1.-s)*.17+(.22+.30*curl*(1.-s))*t*t-.05*s*t;
        float across=abs(xy.y)/w;
        y+=.063*pow(min(across,1.),2.)*(.3+.7*t);
        float thickness=(.027+.040*sin(PI*t))*sqrt(max(1.-min(across*across,.94),.06));
        float top=abs(q.y-y)-thickness;
        float end=max(.036-xy.x,xy.x-.036-extent);
        float d=smax(top,max(abs(xy.y)-w,end),.018)*.25;
        if(d<best.d)best=Rosette(d,t,j,sat(abs(xy.y)/w));
    }
    best.d*=spread;
    return best;
}
