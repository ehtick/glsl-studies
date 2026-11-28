// Ripple Dish
const float liquidIOR = 1.333, inclusionIOR = 1.0;
const vec3 liquidAbsorption = vec3(0.045, 0.013, 0.006);
const vec3 inclusionAbsorption = vec3(0.);
const bool dispersive = false;
Media regions(vec3 p) {
    Vessel v = cup(p, .90, .14, .60, .048, .085);
    float r = length(p.xz - vec2(-.25, .12));
    float edge = smoothstep(.0, .18, v.wallGap);
    float wave = .045 * edge * cos(18. * r - 2. * uTime) * exp(-1.5 * r);
    Media m = filled(v, p, .39 + wave, .026);
    m.field.y *= .65;
    return m;
}
