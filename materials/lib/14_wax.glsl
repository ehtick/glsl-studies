// Cylindrical candle with flows tapering from the rim. run controls their length.
// radius, height > 0; local y starts at the candle base.
struct WaxRunoff { float d; float drip; float pool; float age; };
WaxRunoff waxRunoff(vec3 p,float radius,float height,float run){
    float r=length(p.xz), t=sat(p.y/height);
    float a=atan(p.z,p.x+1e-8);
    float dr=0., age=0.;
    for(int i=0;i<9;i++){
        float j=float(i);
        float seed=hash11(j+11.);
        float phase=(j+.32*seed)*TAU/9.;
        float w=cos(a-phase-.10*sin(p.y*5.+j));
        float start=1.-run*(.16+.79*seed);
        float taper=smoothstep(start,start+.10,t);
        float lobe=smoothstep(.984-.007*seed,.999,w)*taper;
        float cap=exp(-pow((t-start-.055)/.046,2.));
        float h=lobe*(.030+.048*cap);
        if(h>dr){dr=h;age=seed;}
    }
    float wall=r-radius*(1.+.019*sin(a*5.)-.034*t)-dr;
    float pool=1.-smoothstep(.055,.20,r);
    float top=height-.075*pool+.018*sin(a*3.)*smoothstep(.12,radius,r);
    float limits=max(-p.y,p.y-top);
    return WaxRunoff(smax(wall,limits,.026)*.65,dr,pool,age);
}
