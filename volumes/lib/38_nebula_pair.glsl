// Nebula pair
vec3 experiment(vec2 uv) {
    vec3 star = vec3(.28, .12, .04), L = vec3(0.), T = vec3(1.);
    float ds = 2. / 64.;
    for (int j = 0; j < 64; j++) {
        vec3 p = vec3(uv, 1. - ds * (float(j) + .5));
        p.x += .05 * sin(.36 * uTime) * p.z;
        float clump = .2 + 2. * sq(billow(4.6 * p));
        float dust = clump * exp(-3.4 * dot(p - vec3(-.42, -.05, 0.), p - vec3(-.42, -.05, 0.)));
        float r = length(p - star);
        float ion = clump * bell(r - .51, .16);
        vec3 k = dust * vec3(.85, 1.25, 1.9);
        vec3 reflected = dust * vec3(.12, .43, 1.35) / (.13 + r * r);
        vec3 emitted = ion * vec3(2.2, .13, .30);
        vec3 source = uDebug == 2 ? reflected : (uDebug == 3 ? emitted : reflected + emitted);
        L += T * segmentWeight(k, ds) * source;
        T *= exp(-k * ds);
    }
    return L + (uDebug == 0
                    ? T * (nightSky(uv) + vec3(6., 5., 4.) * bell(length(uv - star.xy), .012))
                    : vec3(0.));
}
