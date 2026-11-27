// Bound connected branch cluster. growth in [0,1] reduces secondary branches.
// Corallites are bounded texture relief; branch lengths never change with pores.
struct CoralFork { float d; float polyp; float tip; };
float coralTube(vec3 p,vec3 a,vec3 b,float ra,float rb){
    vec3 ab=b-a;
    float t=sat(dot(p-a,ab)/max(dot(ab,ab),1e-6));
    return (length(p-a-t*ab)-mix(ra,rb,t))*.84;
}
CoralFork coralFork(vec3 p,float scale,float growth){
    vec3 q=p/scale;
    vec3 base=vec3(0.,.06,0.);
    float d=coralTube(q,base,vec3(.04,1.23,.06),.17,.064);
    float tip=0.;
    for(int i=0;i<6;i++){
        float j=float(i);
        float a=j*2.39996;
        vec3 side=vec3(cos(a),0.,sin(a));
        vec3 root=mix(base,vec3(.04,1.02,.06),.17+.10*j);
        vec3 elbow=root+.30*side+vec3(0.,.25,0.);
        vec3 top=elbow+side*(.15+.05*cos(3.*j))+vec3(0.,.43+.05*cos(j),0.);
        float stem=min(coralTube(q,root,elbow,.093,.073),coralTube(q,elbow,top,.075,.046));
        if(growth>.02){
            vec3 shoot=mix(elbow,top,.39);
            vec3 end=shoot+growth*(.29*side.yzx+vec3(.0,.24,.0));
            stem=smin(stem,coralTube(q,shoot,end,.051,.035),.055);
        }
        d=smin(d,stem,.062);
        tip=max(tip,1.-smoothstep(.045,.25,length(q-top)));
    }
    vec3 cells=floor(q*31.);
    vec3 hp=hash33(cells);
    float polyp=(1.-smoothstep(.13,.32,length(fract(q*31.)-(.35+.30*hp))));
    d+=.007*polyp;
    return CoralFork(d*scale,polyp,tip);
}
