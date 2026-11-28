// Range gated fog
vec3 experiment(vec2 uv) {
    float gate = 3.99 + 1.36 * sin(.78 * uTime - 2.14);
    vec3 ray = normalize(vec3(.44 * uv, -1.)), L = vec3(0.);
    float target = 9.;
    vec3 paint = vec3(0.);
    for (int j = 0; j < 2; j++) {
        float z = 1.35 + 1.23 * float(j), t = -z / ray.z;
        vec2 q = t * ray.xy - vec2(j == 0 ? -.32 : .55, 0.);
        if (abs(q.x) < .23 && abs(q.y) < .30 && t < target) {
            target = t;
            paint = mix(vec3(.8, .24, .055), vec3(.15, .80, .90), float(j)) *
                    (.55 + .45 * smoothstep(.02, .04, abs(q.y)));
        }
    }
    float ds = min(target, 3.2) / 48.;
    for (int j = 0; j < 48; j++) {
        float t = ds * (float(j) + .5);
        L += ds * vec3(.16, .29, .36) * exp(-.55 * t) * bell(2. * t - gate, .54);
    }
    return L + paint * 4. * exp(-.55 * target) * bell(2. * target - gate, .54);
}
