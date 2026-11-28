// Fluorescent dye
vec3 experiment(vec2 uv) {
    float excitation = .5 + .5 * cos(.67 * uTime);
    float tilt = .16 * sin(.49 * uTime);
    float beam = bell(uv.y - tilt * uv.x, .070);
    vec3 L = vec3(.006, .009, .024);
    float T = 1.;
    // Each slab absorbs blue pump photons along X; green emission exits along Z.
    for (int j = 0; j < 48; j++) {
        float z = -.53 + 1.06 * (float(j) + .5) / 48.;
        float width = .75 * sqrt(max(0., 1. - sq(uv.y / .73) - sq(z / .54)));
        if (abs(uv.x) >= width)
            continue;
        float pump = excitation * beam * exp(-2.8 * (uv.x + width));
        float ds = 1.06 / 48.;
        L += T * ds * vec3(.12, 2.6, .48) * 2.8 * pump;
        T *= exp(-.52 * ds);
    }
    float silhouette = sphereMask(uv / vec2(.75, .73), 1.);
    return L + vec3(.025, .05, .10) * silhouette +
           excitation * beam * vec3(.025, .10, 1.65) * exp(-2.8 * clamp(uv.x + .75, 0., 1.5));
}
