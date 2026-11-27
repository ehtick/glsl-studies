// A spherical cap clipped at the contact plane y = 0, angle in (0, PI).
struct DewCap { float d; float rim; float height; };
DewCap dewCap(vec3 p,float radius,float angle){
    float c=cos(angle), y0=-radius*c;
    float sphere=length(p-vec3(0.,y0,0.))-radius;
    float h=radius*(1.-c);
    float d=max(sphere,-p.y);
    return DewCap(d,1.-smoothstep(0.,h*.40,p.y),sat(p.y/h));
}
