// Bioluminescent wake
vec3 experiment(vec2 uv) {
    vec2 hull = vec2(.70 * sin(.48 * uTime), .20 * sin(.96 * uTime));
    vec3 L = vec3(.002, .009, .017);
    for (int j = 0; j < 96; j++) {
        float age = 3. * (float(j) + .5) / 96., t = uTime - age;
        vec2 origin = vec2(.70 * sin(.48 * t), .20 * sin(.96 * t));
        for (int side = 0; side < 2; side++) {
            vec2 q = uv - origin - vec2(0., (side == 0 ? -1. : 1.) * (.035 + .14 * age));
            float plume = exp(-dot(q, q) / (.001 + .005 * age)) * exp(-1.9 * age);
            L += plume * vec3(.008, .18, .31) * (.22 + 1.9 * grain(vec3(uv * 92., 2.)));
        }
    }
    float body = length((uv - hull) / vec2(.14, .056));
    return mix(L, vec3(.02, .036, .045), 1. - smoothstep(.9, 1., body));
}
