#ifndef GLSL_STUDIES_WIND
#define GLSL_STUDIES_WIND

// Steady periodic response of a damped spring to cos(n*phase).
float windSpringHarmonic(float phase, float n) {
    float ratio = n / 3.35;
    float realPart = 1. - ratio * ratio;
    float loss = 2. * .24 * ratio;
    return (realPart * cos(n * phase) + loss * sin(n * phase))
           / (realPart * realPart + loss * loss);
}

// Returns dimensionless bend, axial roll (radians) and dimensionless edge flex.
vec3 windResponse(float seconds, float period, float intensity, float flutterPhase) {
    float strength = clamp(intensity, 0., 1.);
    if (strength == 0. || period <= 0.) return vec3(0.);
    float phase = 6.28318530718 * (mod(seconds, period) / period);
    float gust = .5 - .5 * cos(phase);
    gust *= gust;
    gust *= gust;
    // sin(phase/2)^8, expanded into four harmonics. Each harmonic gets
    // its own amplitude and phase lag, so the stalk recoils on release.
    float bend = (35. - 56.*windSpringHarmonic(phase,1.) + 28.*windSpringHarmonic(phase,2.)
                  - 8.*windSpringHarmonic(phase,3.) + windSpringHarmonic(phase,4.)) / 128.;
    float load = strength * gust;
    float flutter = smoothstep(.18, .76, load);
    return vec3(strength * bend,
                    .16 * load + .43 * flutter * sin(8.*phase + flutterPhase - .55),
                    flutter * sin(8.*phase + flutterPhase - 1.18));
}

vec3 windSample(float seconds, float period, float intensity) {
    return windResponse(seconds, period, intensity, 0.);
}

// Deterministic [0,1) variate. Keep the same persistent ID through reordering/LOD.
float windTrait(highp uint id, highp uint stream) {
    highp uint x = id * 747796405u + stream * 2891336453u + 1u;
    x ^= x >> 16u;
    x *= 2246822519u;
    x ^= x >> 13u;
    x *= 3266489917u;
    x ^= x >> 16u;
    return float(x >> 8u) / 16777216.;
}

// waveVector points downwind, in gust cycles per world unit. Its reciprocal
// magnitude is the distance between fronts. Use the same field for all leaves.
// One period contains one main gust. The envelope repeats after three gusts.
vec3 windInstanceSample(float seconds, float period, float intensity,
                        vec3 restAnchorWorld, vec3 waveVector, highp uint persistentID) {
    if (period <= 0. || intensity <= 0.) return vec3(0.);
    float cycles = mod(seconds, 3. * period) / period - dot(restAnchorWorld, waveVector);
    float envelope = .84 + .16*cos(2.09439510239 * cycles);
    float lag = .035 * (windTrait(persistentID, 0u) - .5);
    float flutterPhase = 6.28318530718 * windTrait(persistentID, 1u);
    vec3 response = windResponse((cycles-lag)*period, period,
                                 clamp(intensity, 0., 1.) * envelope, flutterPhase);
    response.x *= mix(.82, 1.18, windTrait(persistentID, 2u));
    response.yz *= mix(.75, 1.25, windTrait(persistentID, 3u));
    return response;
}

// axis points from the attachment to the free end. direction selects the
// transverse bending direction. A parallel or zero direction uses a stable
// fallback. Frame columns are orthonormal local x, bend direction, and axis.
mat3 windFrame(vec3 axis, vec3 direction) {
    float axisLength = length(axis);
    vec3 z = axisLength > 0.0 ? axis / axisLength : vec3(0., 0., 1.);
    vec3 y = direction - z * dot(direction, z);
    if (dot(y, y) <= 1e-10 * max(1., dot(direction, direction))) {
        vec3 ref = abs(z.y) < .9 ? vec3(0., 1., 0.) : vec3(1., 0., 0.);
        y = ref - z * dot(ref, z);
    }
    y = normalize(y);
    return mat3(cross(y, z), y, z);
}

// pose.x is tip displacement in object units, pose.y is tip twist in radians.
// The two ends join constant poses with zero first derivative.
vec2 windSection(float station, float span, vec2 pose) {
    return span > 0. ? pose * smoothstep(0., span, station) : vec2(0.);
}

vec2 windRotate(vec2 p, float angle) {
    float c = cos(angle), s = sin(angle);
    return mat2(c, s, -s, c) * p;
}

vec3 windDeform(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose) {
    if (span <= 0. || all(equal(pose, vec2(0.)))) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.) return point;
    vec2 section = windSection(p.z, span, pose);
    p.xy = windRotate(p.xy, section.y) + vec2(0., section.x);
    return anchor + frame * p;
}

vec3 windRestPoint(vec3 point, vec3 anchor, mat3 frame, float span, vec2 pose) {
    if (span <= 0. || all(equal(pose, vec2(0.)))) return point;
    vec3 p = transpose(frame) * (point - anchor);
    if (p.z <= 0.) return point;
    vec2 section = windSection(p.z, span, pose);
    p.xy = windRotate(p.xy - vec2(0., section.x), -section.y);
    return anchor + frame * p;
}

// Conservative isotropic padding for an object-space rest AABB.
// radius bounds rest geometry's transverse distance from the anchor axis.
float windPaddingRadius(float radius, vec2 pose) {
    return abs(pose.x) + max(0., radius) * min(2., abs(pose.y));
}

// queryRadius bounds transverse distance over the entire marched WORLD
// region (in the same coordinate system as the anchor), including empty space.
float windMarchScale(float queryRadius, float span, vec2 pose) {
    if (span <= 0.) return 1.;
    float shear = (1.5 / span) * (abs(pose.x)
                + abs(pose.y) * (max(0., queryRadius) + abs(pose.x)));
    return 2. / (sqrt(4. + shear * shear) + shear);
}
#endif
