// Cirrus ice halo
vec3 experiment(vec2 uv) {
    vec2 slope = .58 * (uv - vec2(-.08, .10));
    float angle = scatteringAngle(slope);
    float cirrus = .35 + .87 * billow(vec3(uv * 3., .07 * uTime));
    return daylight(uv) + cirrus * iceRefraction(angle, .012) * vec3(.33, .30, .27) +
           vec3(6., 5.1, 4.2) * bell(angle, .014);
}
