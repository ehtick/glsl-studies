#version 300 es
precision highp float;
precision highp int;

// Efflorescent halite ridges surround low pans. Brine occupies a common equipotential.
// World coordinates in metres; +Y up. See terrain/SECOND_SERIES.md.
uniform vec2 uResolution;
uniform int uView, uLight, uDebug;
uniform float uSlide;    // lateral camera translation in metres
uniform bool uReference; // finer primary traversal for intersection checks
uniform vec3 uEye, uTarget;
out vec4 fragColor;
float sat(float x) { return clamp(x, 0., 1.); }
float hash(vec2 p) {
  vec3 a = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
  a += dot(a, a.yzx + 33.33);
  return fract((a.x + a.y) * a.z);
}
float n(vec2 p) {
  vec2 i = floor(p), f = fract(p);
  f = f * f * (3. - 2. * f);
  return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.), f.x),
             f.y);
}
const mat2 R = mat2(.8, .6, -.6, .8);
float fb(vec2 p) {
  return .54 * n(p) + .27 * n(R * p * 2.03 + 17.) + .13 * n(p * 4.19 - 8.) + .06 * n(R * p * 8.37);
}
float ridge(vec2 p) { return 1. - abs(2. * fb(p) - 1.); }
// Jittered sites: nearest distance, distance contrast at a boundary, cell key.
vec3 cells(vec2 p) {
  vec2 b = floor(p);
  float a = 8., c = 9., k = 0.;
  for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
      vec2 id = b + vec2(i, j);
      float h = hash(id);
      vec2 v = id + .12 + .76 * vec2(h, hash(id + 37.)) - p;
      float d = dot(v, v);
      if (d < a) {
        c = a;
        a = d;
        k = h;
      } else
        c = min(c, d);
    }
  return vec3(sqrt(a), sqrt(c) - sqrt(a), k);
}
float band(float a, float b, float x) { return smoothstep(a, b, x); }
const float UNIT = 7.0, FAR = 3700.0, SLOPE = 2.7, HAZE = 4200.0;
const vec3 EYE = vec3(12.0, 2.9248579, 27.0);
const vec3 LOOK = vec3(-8.0, 0.0180000, -17.0);
const vec3 CLOSE = vec3(-6.0, 1.1180000, -8.0);
const vec3 CLOOK = vec3(0.0, 0.0180000, -2.0);
const vec3 REVERSE = vec3(-9.0, 3.2179999, -17.0);
const vec3 RLOOK = vec3(6.0, 0.1485127, 29.0);
const vec3 SUN = vec3(-0.72, 0.34, -0.49);
float sq(float x) { return x * x; }

float margin(vec2 p) { return band(260., 740., length(p * vec2(.75, 1.))); }
float seam(vec2 p) {
  vec2 k = R * (p + vec2(2.6 * sin(.15 * p.x), 2.1 * sin(.13 * p.y))) / 2.7 +
           .14 * vec2(n(p * .87), n(p * .72 + 7.));
  return cells(k).y;
}
float pan(vec2 p) { return .21 * n(p * .038) + .12 * fb(p * .106) - .133; }
float mountains(vec2 p) { return 11. + 153. * sq(fb(p * .0049)) + 18. * ridge(p * .017); }
float height(vec2 p) {
  float m = margin(p), base = pan(p);
  if (m > .999)
    return base + mountains(p);
  float seamDist = seam(p);
  float saltRidge =
      (.045 + .070 * band(-.01, .085, base)) * exp(-seamDist * 14.) * (.20 + .90 * n(p * .43));
  return base + saltRidge + .016 * fb(p * 4.) + m * mountains(p);
}
vec3 material(vec3 p, vec3 N, float px) {
  float join = exp(-seam(p.xz) * 12.);
  float dry = band(.008, .095, p.y);
  float dust = fb(p.xz * .38);
  vec3 salt = mix(vec3(.45, .371, .285), vec3(.84, .825, .75), .32 + .64 * dry);
  salt = mix(salt, vec3(.94, .927, .84), join * .66);
  vec3 rim = mix(vec3(.185, .127, .115), vec3(.41, .292, .219), dust);
  return mix(salt * (.93 + .12 * dust), rim, band(.03, .39, margin(p.xz)));
}
float water(vec2 p) { return .018; }
vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(45., 15.);
  float cloud = .72 * fb(q * .76) + .20 * fb(q * 3.2) + .08 * fb(q * 12.);
  float vapor = band(.49, .69, cloud) * band(.008, .14, y);
  c = mix(c, mix(vec3(.66, .72, .78), vec3(.97, .955, .91), band(.48, .64, cloud)), vapor * .94);
  float s = max(dot(v, sun), 0.);
  return c + vec3(.28, .19, .09) * pow(s, 14.) + vec3(1., .86, .65) * band(.99991, .99999, s);
}

void main() {
  vec3 eye = EYE, look = LOOK;
  if (uView == 1) {
    eye = CLOSE;
    look = CLOOK;
  }
  if (uView == 2) {
    eye = REVERSE;
    look = RLOOK;
  }
  if (length(uEye - uTarget) > .001) {
    eye = uEye;
    look = uTarget;
  }
  vec3 f = normalize(look - eye),
       right = normalize(cross(abs(f.y) > .999 ? vec3(0, 0, 1) : vec3(0, 1, 0), f)),
       up = cross(f, right);
  eye += uSlide * right;
  vec2 uv = (2. * gl_FragCoord.xy - uResolution) / uResolution.y;
  vec3 v = normalize(f + .50 * (uv.x * right + uv.y * up));
  vec3 sun = normalize(uLight == 1 ? vec3(.32, .94, -.34) : uLight == 2 ? vec3(.8, .17, .4) : SUN);
  float t = 0., lo = 0., gap = 0.;
  bool hit = false;
  int steps = 0;
  // No terrain crosses this ceiling, measured above the regional grade.
  float grade = 0.0, ceiling = 170.0;
  float rise = v.y - grade * v.z;
  float above = eye.y - grade * eye.z - ceiling;
  if (above > 0.)
    t = rise < 0. ? above / -rise : FAR + 1.;
  for (int i = 0; i < 2200; i++) {
    steps = i;
    if (t > FAR)
      break;
    vec3 p = eye + t * v;
    if (p.y - grade * p.z > ceiling + .01 && rise >= 0.) {
      t = FAR + 1.;
      break;
    }
    gap = p.y - max(height(p.xz), water(p.xz));
    if (gap <= 0.) {
      hit = true;
      break;
    }
    lo = t;
    t += max((uReference ? .45 : 1.) *
                 max(UNIT * .0015, t * (i < (uReference ? 920 : 460) ? .0015 : .005)),
             min(gap / (.18 + max(0., -v.y) + (uReference ? SLOPE * 1.85 : SLOPE) * length(v.xz)),
                 FAR * .012));
    if (!uReference && i == 1499)
      break;
  }

  // Refine the first crossed interval before evaluating masks and normals.
  vec3 color = sky(v, sun);
  if (hit) {
    for (int i = 0; i < 7; i++) {
      float m = (t + lo) * .5;
      vec3 p = eye + m * v;
      if (p.y > max(height(p.xz), water(p.xz)))
        lo = m;
      else
        t = m;
    }
    vec3 p = eye + t * v;
    vec2 q = p.xz;
    float ground = height(q), level = water(q), depth = max(0., level - ground);
    float footprint = max(.0001, t / uResolution.y);
    float e = max(UNIT * .0012, footprint * .72);
    vec2 dx = vec2(e, 0.);
    float hx = height(q + dx) - height(q - dx), hz = height(q + dx.yx) - height(q - dx.yx);
    vec3 normal = normalize(vec3(-hx, 2. * e, -hz));
    vec3 albedo = material(vec3(q.x, ground, q.y), normal, footprint);
    float grain = fb(q / (UNIT * .027));
    float bumpScale = UNIT * .025;
    vec2 b = q / bumpScale + vec2(p.y / bumpScale * .65, 0.);
    float fade = 1. - band(.12, .8, footprint / bumpScale);
    normal = normalize(
        normal +
        fade * .22 * vec3(n(b + .1) - n(b - .1), 0., n(b + vec2(.1, -.1)) - n(b - vec2(.1, -.1))));
    albedo *=
        .88 + .19 * grain + .12 * (n(b * 6.) - .5) * (1. - band(.03, .18, footprint / bumpScale));

    // Bound the shadow query; stay near the surface while clearance is small.
    float vis = 1.;
    float reach = UNIT * .015;
    for (int i = 0; i < 64; i++) {
      vec3 a = p + sun * reach;
      float g = a.y - height(a.xz);
      vis = min(vis, sat(.5 + g / (UNIT * .003 + reach * .055)));
      if (vis < .001)
        break;
      reach += clamp(g * .57, reach * .095 + UNIT * .004, reach * .25 + UNIT * .032);
    }
    float nd = max(dot(normal, sun), 0.);
    vec3 illum = vec3(.29, .36, .46) * (.53 + .47 * normal.y) + vec3(1.32, 1.15, .93) * nd * vis;
    color = albedo * illum;
    float projected = footprint / max(.055, abs(v.y));
    float cov = band(.25, 3., projected) * (1. - band(.10, .24, ground));
    float meanBed = mix(ground, pan(q) + .018, cov);
    float wet = 1. - band(.018 - .028 * cov, .083 + .033 * cov, meanBed);
    if (wet > 0.) {
      float rough = mix(.11, .007, wet);
      vec3 wn =
          normalize(mix(normal, vec3(0, 1, 0), max(cov, band(0., .027, depth))) +
                    (1. - cov) * vec3(rough * (n(q * 2.) - .5), 0, rough * (n(q * 1.4 + 4.) - .5)));
      vec3 ref = reflect(v, wn);
      vec3 env = sky(ref, sun);
      float rt = 2.;
      for (int i = 0; i < 38; i++) {
        vec3 a = p + ref * rt;
        if (rt > 15. && a.y < margin(a.xz) * mountains(a.xz)) {
          env = vec3(.36, .285, .24) * (.70 + .45 * fb(a.xz * .014));
          break;
        }
        rt = rt * 1.19 + .7;
        if (rt > FAR)
          break;
      }
      float fres = .038 + .86 * pow(1. - sat(dot(-v, wn)), 4.);
      color = mix(color,
                  mix(albedo * .61, env, fres) +
                      vec3(.82, .75, .58) * pow(max(0., dot(ref, sun)), mix(70., 820., wet)),
                  wet);
    }
    float haze = 1. - exp(-t / HAZE);
    color = mix(color, sky(vec3(v.x, .025, v.z), sun) * .89, haze);
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 2200. : 1500.), sat(depth), t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
