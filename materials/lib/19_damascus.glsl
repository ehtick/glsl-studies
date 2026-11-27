// Spacing > 0. twist is radians per world unit. A coordinate rotation models
// stock torsion before cutting; the material field stays continuous over bends.
struct DamascusEtch { float h; float alloy; float seam; float orientation; };
DamascusEtch damascusEtch(vec3 p,float spacing,float twist){
    vec3 q=p;
    q.yz=rot2(p.x*twist)*p.yz;
    float u=(q.y+.18*sin(q.z*5.2)+.05*sin(q.x*6.+q.z*9.))/spacing;
    float phase=cos(TAU*u);
    float alloy=smoothstep(-.19,.18,phase);
    float seam=1.-smoothstep(.02,.23,abs(phase));
    return DamascusEtch(spacing*.049*alloy,alloy,seam,p.x*twist);
}
