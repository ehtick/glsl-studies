// Night limb airglow
vec3 experiment(vec2 uv) {
    vec3 center = vec3(0., -2.93, 0.), eye = vec3(0., .12, 4.);
    vec3 ray = normalize(vec3(.59 * uv.x, .42 * uv.y - .29, -1.));
    vec3 q = eye - center;
    float b = dot(q, ray), c = dot(q, q), planet = 3.;
    float outer = b * b - c + sq(planet + .22);
    if (outer <= 0.)
        return nightSky(uv);
    float lo = max(0., -b - sqrt(outer)), hi = -b + sqrt(outer), rock = b * b - c + planet * planet;
    bool ground = rock > 0. && -b - sqrt(max(0., rock)) > 0.;
    if (ground)
        hi = min(hi, -b - sqrt(rock));
    vec3 L = vec3(0.);
    float ds = max(0., hi - lo) / 72.;
    for (int j = 0; j < 72; j++) {
        vec3 p = q + ray * (lo + (float(j) + .5) * ds);
        float h = length(p) - planet;
        float wave = .76 + .24 * sin(12. * atan(p.x, p.z) + 6. * p.z - .55 * uTime);
        L += ds * wave *
             (vec3(.11, 1.7, .46) * bell(h - .065, .014) +
              vec3(.93, .11, .08) * bell(h - .122, .026));
    }
    return L + (ground ? vec3(.003, .008, .013) : nightSky(uv));
}
