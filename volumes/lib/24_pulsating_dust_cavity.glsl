// Pulsating dust cavity
vec3 experiment(vec2 uv) {
    vec3 L = nightSky(uv);
    float ds = 2.4 / 80.;
    for (int j = 0; j < 80; j++) {
        float z = -1.2 + (float(j) + .5) * ds;
        vec3 p = vec3(uv, z);
        float r = length(p);
        float wall = bell(r - .77 - .10 * billow(4. * p), .065);
        float delay = r - z;
        float pulse = .05 + pow(.5 + .5 * cos(5. * (uTime - delay)), 6.);
        L += ds * wall * pulse * (.4 + 1.6 * billow(8. * p)) *
             mix(vec3(2.7, .72, .24), vec3(.4, .95, 2.3), smoothstep(-.25, .25, z));
    }
    return L + vec3(3., 2., 1.) * bell(length(uv), .023) *
                   (.08 + .92 * pow(.5 + .5 * cos(5. * uTime), 6.));
}
