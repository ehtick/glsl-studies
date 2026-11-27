// count is an integer >= 3. cap = radius and crown rise. The underside is
// ribbed with primary gills plus shorter lamellae that fade in toward the rim.
struct MushroomGills { float d; float gill; float radius; float rib; };
MushroomGills mushroomGills(vec3 p,vec2 cap,float count,float lamellae){
    float r=length(p.xz)/cap.x;
    float angle=atan(p.z,p.x+1e-8);
    float w=1.+.061*sin(5.*angle)+.033*cos(9.*angle);
    float a=angle+ .13*r*r*sin(4.*angle);
    float phase=a*count/TAU;
    float ray=pow(.5+.5*cos(TAU*phase),8.);
    float shortRay=pow(.5-.5*cos(TAU*phase),10.)*smoothstep(.43,.68,r)*lamellae;
    float rib=max(ray,shortRay)*smoothstep(.13,.40,r);
    float body=cap.y*(.74-.77*r*r)+.040*r*sin(5.*angle);
    float thick=(.075+.035*(1.-sat(r)))*(.35+.65*sqrt(max(1.-min(r,1.),0.)));
    float under=p.y-(body-thick);
    float upper=p.y-(body+thick);
    float lower=-under-.061*rib;
    float d=max(max(lower,upper),(r-w)*cap.x);
    return MushroomGills(d*.24,step(upper,lower),r,rib);
}
