// Fluted Crystal
const float liquidIOR = 1.333, inclusionIOR = 1.0;
const vec3 liquidAbsorption = vec3(0.052, 0.015, 0.018);
const vec3 inclusionAbsorption = vec3(0.);
const bool dispersive = false;
Media regions(vec3 p) {
    float a = atan(p.z, p.x + .000001);
    float flute = .037 * cos(14. * a);
    Vessel v = cup(p, .57, .12, 1.48, .097, .21);
    float outer = shellBand(p, .57 + flute, .12, .005, 1.48, .024);
    v.glass = max(outer * .62, -v.cavity);
    return filled(v, p, .94, .032);
}
