// Eclipse Shadow
const float anisotropy = 0.46;
const vec3 albedo = vec3(0.88, 0.86, 0.98), ambient = vec3(0.075, 0.07, 0.11);
const vec3 skyLow = vec3(0.036, 0.0336, 0.0528), skyHigh = vec3(0.06, 0.056, 0.088);
float density(vec3 p) {
    return .39 + .15 * billow(p * 2.6);
}
#define VOLUME_BLOCKER
float blockerT(vec3 o, vec3 d) {
    vec3 v = o - vec3(-.46, .37, .06);
    float b = dot(v, d), h = b * b - dot(v, v) + .28 * .28;
    if (h <= 0.)
        return 1.e4;
    float t = -b - sqrt(h);
    return t > .0001 ? t : 1.e4;
}
Lamp lighting(vec3 p) {
    vec3 l = normalize(vec3(-.91, .43 + .09 * sin(.55 * uTime), -.48));
    return distant(l, vec3(8., 9.5, 12.) * float(blockerT(p, l) > 8.));
}
vec3 domainExtent() {
    return vec3(3.8, 1.85, 2.6);
}
