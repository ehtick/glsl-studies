#version 300 es
precision highp float;
precision highp int;

// Differential stripping of tilted sandstone ribs along a plunging fold.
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
float band(float a, float b, float x) { return smoothstep(a, b, x); }
const float UNIT = 22.0, FAR = 1900.0, SLOPE = 3.7, HAZE = 2450.0;
const vec3 EYE = vec3(-112.0, 84.1651230, -155.0);
const vec3 LOOK = vec3(6.0, 24.1359348, 27.0);
const vec3 CLOSE = vec3(-53.0, 19.6286488, -65.0);
const vec3 CLOOK = vec3(-21.0, 24.2156773, 6.0);
const vec3 REVERSE = vec3(86.0, 79.9917450, 124.0);
const vec3 RLOOK = vec3(-38.0, 18.4922180, 0.0);
const vec3 SUN = vec3(-0.53, 0.49, -0.72);
float sq(float x) { return x * x; }

float strike(vec2 p) {
  return p.x - .29 * p.y + 26. * sin(.011 * p.y + .5) + .0016 * sq(clamp(p.y, -145., 145.)) +
         5. * sin(.024 * p.y);
}
// Long dip slope on one side of each marker bed; short resistant scarp on the other.
float rib(float s, float crest, float w, float h) {
  float d = s - crest;
  return h * (d < 0. ? pow(sat(1. + d / w), 1.16) : 1. - band(0., w * .26, d));
}
float relief(vec2 p) {
  float s = strike(p);
  float r = max(max(rib(s, -107., 45., 26.), rib(s, -57., 38., 21.)),
                max(rib(s, -11., 41., 33.), rib(s, 49., 52., 40.)));
  return max(r, max(rib(s, 112., 49., 27.), rib(s, 154., 30., 14.)));
}
float height(vec2 p) {
  float r = relief(p);
  float notch = abs(p.y - 54. - .54 * p.x - 7. * sin(.052 * p.x));
  float cut = abs(p.y - .31 * p.x - 17. * sin(.031 * p.x) + 39.);
  float strength = (.68 + .32 * band(2., 12., cut)) * (.64 + .62 * n(p * .012)) *
                   (.42 + .58 * band(2., 19., notch));
  float joint = abs(fract((p.y + .28 * p.x) / 8.3 + .26 * n(p * .14)) - .5);
  float farR = band(200., 475., length(p)) * (105. * sq(fb(p * .005)) + 12. * ridge(p * .022));
  vec2 tile = vec2(strike(p) * .62 + .14 * p.y, p.y * .48) + .23 * sin(p.yx * .27);
  vec2 id = floor(tile);
  float chip = hash(id);
  vec2 uv = abs(fract(tile) - (.46 + .08 * vec2(chip, hash(id + 8.))));
  float plate = max(0., min(.65 + .3 * uv.x, 1. - max(uv.x * 2.6, uv.y * 2.25)));
  float talus = band(.4, 5., r) * (1. - band(12., 24., r)) * band(.35, .72, n(p * .088));
  return .76 * talus * plate * band(.45, .83, chip) + r * strength + 4. * fb(p * .046) +
         band(2., 18., r) * (2.1 * ridge(p * .17) - 1.36 * exp(-joint * 13.)) + farR;
}
vec3 material(vec3 p, vec3 N, float px) {
  float s = strike(p.xz);
  float bedding = (p.y - .57 * s) * .36;
  float cap = band(9., 21., relief(p.xz));
  float joint = fb(vec2(s * .18, p.z * .085));
  vec3 stone =
      mix(vec3(.16, .145, .109), vec3(.43, .362, .244), .52 * joint + .48 * n(vec2(bedding, 1.)));
  vec3 scrub = mix(vec3(.083, .109, .049), vec3(.29, .265, .135), fb(p.xz * .34));
  return mix(scrub, stone, sat(cap * .77 + band(.04, .27, 1. - N.y)));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(36., 12.);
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
  float grade = 0.0, ceiling = 165.0;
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
    gap = p.y - height(p.xz);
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
      if (p.y > height(p.xz))
        lo = m;
      else
        t = m;
    }
    vec3 p = eye + t * v;
    vec2 q = p.xz;
    float ground = height(q);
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

    float haze = 1. - exp(-t / HAZE);
    color = mix(color, sky(vec3(v.x, .025, v.z), sun) * .89, haze);
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 2200. : 1500.), 0., t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
