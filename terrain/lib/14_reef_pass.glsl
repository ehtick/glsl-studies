#version 300 es
precision highp float;
precision highp int;

// A breached reef platform surrounds a drowned lagoon. The cay sits on the leeward flat.
// World coordinates in metres; +Y up. See terrain/SECOND_SERIES.md.
uniform vec2 uResolution;
uniform int uView, uLight, uDebug;
uniform float uTime;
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
const float UNIT = 29.0, FAR = 2400.0, SLOPE = 1.8, HAZE = 6500.0;
const vec3 EYE = vec3(363.0, 279.0000000, -385.0);
const vec3 LOOK = vec3(0.0, 0.0000000, -3.0);
const vec3 CLOSE = vec3(91.0, 5.2650390, -200.0);
const vec3 CLOOK = vec3(27.0, 0.0000000, -96.0);
const vec3 REVERSE = vec3(-355.0, 178.0000000, 370.0);
const vec3 RLOOK = vec3(30.0, 0.0000000, 0.0);
const vec3 SUN = vec3(-0.46, 0.81, -0.34);
float sq(float x) { return x * x; }

float reefRadius(vec2 p) {
  vec2 a = p * vec2(.79, 1.);
  vec2 d = a / max(.01, length(a));
  return length(a) - 228. - 23. * sin(3.4 * d.x + 2. * d.y) - 21. * n(d * 5.8) - 4. * n(d * 15.);
}
float pass(vec2 p) {
  return min(length((p - vec2(-291, 20)) / vec2(67, 42)),
             length((p - vec2(80, 232)) / vec2(49, 78)));
}
float cay(vec2 p) {
  float r = reefRadius(p);
  float arc = length((p - vec2(118, -218)) / vec2(87, 42));
  return exp(-sq((r + 5.) / 14.)) * exp(-arc * arc);
}
float height(vec2 p) {
  float r = reefRadius(p), passes = 1. - band(.35, 1.17, pass(p));
  float f = fb(p * .022);
  float lagoon = -3. - 12. * (1. - band(-161., -29., r)) - 6. * f + 6. * band(.43, .66, f);
  float shelf = mix(lagoon, -.72, band(-67., -12., r + 17. * (f - .5)));
  shelf -= 25. * band(10., 63., r);
  float coral = band(-80., -13., r) * (1. - band(6., 38., r));
  float head = band(.46, .71, fb(p * .25)) * (.38 + .62 * band(.30, .68, f));
  float scours = exp(-sq((p.y - 20. - .13 * (p.x + 291.) - 8. * sin(.032 * p.x)) / 12.)) *
                 band(-60., -8., -p.x);
  shelf -= coral * 2.8 * band(.44, .68, n(p * .024));
  return shelf + coral * (.62 * head + .22 * ridge(p * .69)) + 3.85 * cay(p) -
         passes * (8.2 + 2.4 * f) - 2.8 * scours * (1. - band(28., 65., r));
}
vec3 material(vec3 p, vec3 N, float px) {
  float r = reefRadius(p.xz);
  float growth = band(-76., -42., r) * (1. - band(16., 35., r)) * (1. - band(.08, .48, cay(p.xz)));
  float head = band(.42, .65, fb(p.xz * .26));
  float ripple = sin(p.x * .91 + p.z * 1.7 + 3. * n(p.xz * .15)) * (1. - band(.1, .85, px));
  vec3 sand = vec3(.72, .65, .48) * (.87 + .15 * fb(p.xz * .8) + .045 * ripple);
  vec3 reef = mix(vec3(.124, .143, .095), vec3(.39, .32, .19), fb(p.xz * .69));
  return mix(sand, reef,
             growth * band(.35, 1.1, pass(p.xz)) *
                 mix(.16 + .48 * head, .81 + .18 * head, band(.36, .62, n(p.xz * .026))));
}
float water(vec2 p) { return 0.; }
vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(42., 14.);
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
  float grade = 0.0, ceiling = 8.0;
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
    if (depth > 0.) {
      float amp = 1. - band(.3, 2.1, footprint);
      float r = reefRadius(q);
      float exposure = band(-32., 20., r) * band(.50, 1.18, pass(q));
      float fetch = band(.18, 4., depth);
      vec2 adv = q - vec2(.85, .31) * uTime;
      vec2 w = R * adv;
      float pack = n(w * .094);
      float phase = w.x * .63 + 2.4 * n(w * .12) + .6 * sin(w.y * .29);
      vec2 cap = vec2(n(adv * vec2(.72, .37) + 13.) - n(adv * vec2(.72, .37)),
                      n(w * .66 + 7.) - n(w * .66));
      vec2 tilt = (.015 + .042 * fetch + .043 * exposure) * cap +
                  .046 * exposure * pack * cos(phase) * vec2(.8, .35);
      vec3 wn = normalize(vec3(amp * tilt.x, 1., amp * tilt.y));
      vec3 under = refract(v, wn, 1. / 1.333);
      float path = depth / max(.45, -under.y);
      vec2 bottom = q + under.xz * path;
      float seabed = height(bottom);
      path = max(0., -seabed) / max(.45, -under.y);
      vec3 tr = exp(-path * vec3(.32, .093, .060));
      vec3 bottomColor = material(vec3(bottom.x, seabed, bottom.y), vec3(0, 1, 0), footprint);
      vec3 vol = mix(vec3(.019, .257, .25), vec3(.009, .108, .174), band(3., 18., path));
      float lens = sq(ridge(bottom * .79 + uTime * .06));
      bottomColor *= .85 + .25 * lens * exp(-.21 * path);
      float fres = .023 + .91 * pow(1. - sat(dot(-v, wn)), 5.);
      vec3 ref = reflect(v, wn);
      color = mix(bottomColor * tr + vol * (1. - tr), sky(ref, sun), fres);
      color += vec3(.8, .75, .59) * pow(max(0., dot(ref, sun)), 880.);
      float crest = band(1., 6., reefRadius(q)) * (1. - band(10., 24., reefRadius(q))) *
                    (1. - band(.22, 1.4, depth));
      float lace = band(.48, .67, fb(q * .7) + .16 * cos(phase));
      color = mix(color, vec3(.78, .86, .84),
                  crest * lace * (.09 + .64 * exposure * band(.28, .66, n(q * .052))));
    }
    float haze = 1. - exp(-t / HAZE);
    color = mix(color, sky(vec3(v.x, .025, v.z), sun) * .89, haze);
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 2200. : 1500.), sat(depth), t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  // Outside the reef query the sea continues to the geometric horizon, not a spherical far clip.
  if (!hit && v.y < 0. && uDebug == 0) {
    float openT = -eye.y / v.y;
    float fres = .023 + .91 * pow(1. - sat(-v.y), 5.);
    vec3 deep = mix(vec3(.009, .108, .174), sky(reflect(v, vec3(0, 1, 0)), sun), fres);
    color = mix(deep, sky(vec3(v.x, .025, v.z), sun) * .89, 1. - exp(-openT / HAZE));
  }
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
