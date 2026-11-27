// A single continuous honeycomb field. pitch > 0; web is half-wall thickness.
// pull > 0 is expansion along z. h is returned separately for open-sheet clipping.
struct PaperCell { float d; float h; float fibre; float joint; };
PaperCell paperCell(vec3 p,float pitch,float web,float pull){
    vec2 q=p.xz / (pitch*vec2(1.,pull));
    vec2 spacing=vec2(1.,sqrt(3.));
    vec2 a=mod(q+.5*spacing,spacing)-.5*spacing;
    vec2 b=mod(q,spacing)-.5*spacing;
    vec2 local=abs(dot(a,a)<dot(b,b)?a:b);
    float side=max(local.x,dot(local,vec2(.5,.8660254)));
    float d=abs(side-.5)*pitch-web;
    float h=.23+.02*sin(p.x*3.+p.z*2.)+.014*vnoise(p.xz*12.);
    float joint=smoothstep(.27,.31,local.y);
    float fibre=vnoise(vec2((p.x+p.z)*94.,p.y*27.));
    return PaperCell(max(d*.74,max(-p.y,p.y-h)),h,fibre,joint);
}
