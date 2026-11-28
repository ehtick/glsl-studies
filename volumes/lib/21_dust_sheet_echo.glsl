// Dust sheet echo
vec3 experiment(vec2 uv) {
    vec3 L = nightSky(uv);
    float age = .14 + mod(.26 * uTime, 1.55);
    // Distant observer along +Z. Delay is (star-to-dust distance minus z)/c, c=1.
    for (int j = 0; j < 48; j++) {
        float z = .18 + .20 * (float(j) + .5) / 48. + .13 * uv.x;
        vec3 p = vec3(uv, z);
        float delay = length(p) - z;
        float dust = .12 + 1.7 * sq(billow(5. * p) + .18 * sin(12. * uv.y + 3. * uv.x));
        L += dust * bell(age - delay, .044) * vec3(.54, .80, 1.30) / (48. * dot(p, p));
    }
    return L + vec3(2., 1.5, 1.) * bell(length(uv), .012) * exp(-2. * age);
}
