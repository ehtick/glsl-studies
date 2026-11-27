#version 300 es
precision highp float;
precision highp int;

// Glacial scour excavates an enclosed basin between jointed and exfoliating slabs.
// World coordinates in metres; +Y up. See terrain/README.md.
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
const float UNIT = 24., FAR = 1300., SLOPE = 5.5, HAZE = 2550., WAVE = 0.95, WDEPTH = 0.69;
const vec3 WATERC = vec3(.037, .104, .111);
const vec3 EYE = vec3(-20, 4, -16);
const vec3 LOOK = vec3(2, 2, 47);
const vec3 CLOSE = vec3(-13, 1.7, -9);
const vec3 CLOOK = vec3(-4, 1, 1);
const vec3 REVERSE = vec3(20, 5, 73);
const vec3 RLOOK = vec3(-8, 1, -15);
const vec3 SUN = vec3(-.82, .48, -.32);
vec2 grainAxis(vec2 p) { return R * p; }
float height(vec2 p) {
  vec2 a = grainAxis(p);
  float basin = length((p - vec2(2, 25)) / vec2(19, 36));
  float knoll = fb(a * vec2(.041, .083));
  float relief = 2. + 11. * knoll + 3.8 * sin(.087 * a.x + .045 * a.y);
  float gouge = band(.56, 1.48, basin);
  float farR = band(72., 186., length(p - vec2(0, 25))) * (16. + 42. * ridge(p * .015));
  float joint = abs(fract(a.x / 9. + .07 * sin(.24 * a.y) + .12 * n(a * .14)) - .5);
  float slab = relief * gouge + farR;
  float lamina = fract(slab / 3.6 + a.y * .012);
  float skin = .43 * band(.10, .43, lamina) * (1. - band(.64, .95, lamina));
  return -1.8 + slab + skin + .36 * fb(p * .44) - .62 * exp(-joint * 32.) * gouge;
}
float water(vec2 p) { return 0.; }
vec3 material(vec3 p, vec3 N, float px) {
  vec2 a = grainAxis(p.xz);
  float seam = abs(fract(a.x / 9. + .07 * sin(.24 * a.y) + .12 * n(a * .14)) - .5);
  float grit = fb(a * 2.6);
  float mica = n(a * 18.);
  float stripe = fb(a * vec2(.52, .093));
  vec3 rock = mix(vec3(.208, .199, .184), vec3(.585, .567, .523), stripe + .16 * (grit - .5));
  rock *= 1. + (mica - .5) * .32 * (1. - band(.014, .08, px));
  float moss = (1. - band(.012, .097, seam)) * band(.68, .98, N.y) +
               band(.52, .72, fb(a * .22)) * band(.82, .99, N.y) * .7;
  return mix(rock, vec3(.16, .164, .087), sat(moss)) * (.59 + .41 * band(.06, 1.1, p.y));
}
// A gravel facet is anchored in its cell; filter contrast as the stone becomes subpixel.
float clasts(vec2 q, float diameter, float px) {
  vec3 c = cells(q / diameter);
  float support = 1. - band(.16, .43, c.x);
  return (support * (.4 + c.z) * (.48 + .52 * n(q / diameter * 4.)) - .17) *
         (1. - band(.12, .9, px / diameter));
}
vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(36., 9.);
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
  } else {
    eye.y += height(eye.xz);
    look.y += height(look.xz);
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
  float grade = 0., ceiling = 83.;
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
    if (!uReference && i == 899)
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
    albedo *= 1. + .85 * (1. - band(.4, 2.2, p.y)) * clasts(q, .19, footprint);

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
      vec2 w = q / WAVE;
      float phase = w.x + 1.7 * w.y + 4. * n(w * .12) - uTime;
      float amp = .10 * (1. - band(.12, .75, footprint / WAVE));
      vec3 wn = normalize(vec3(.032 * cos(phase) + .035 * (n(w * 2.) - .5), 1.,
                               .046 * cos(phase) + .026 * sin(w.y * 3.1 + uTime)) *
                          vec3(amp, 1., amp));
      vec3 refl = reflect(v, wn);
      vec3 reflected = sky(refl, sun);
      float rt = .55;
      for (int ri = 0; ri < 105; ri++) {
        vec3 rp = p + refl * rt;
        float h = height(rp.xz);
        if (rp.y < h) {
          vec2 e2 = vec2(.28, 0.);
          vec3 rn = normalize(vec3(h - height(rp.xz + e2), .28, h - height(rp.xz + e2.yx)));
          reflected = material(vec3(rp.x, h, rp.z), rn, footprint * 2.) *
                      (vec3(.29, .36, .46) + vec3(1.1, .99, .85) * max(0., dot(rn, sun)));
          break;
        }
        rt += clamp((rp.y - h) * .36, .26, 10.);
        if (rt > 330.)
          break;
      }
      float fres = .035 + .90 * pow(1. - sat(dot(-v, wn)), 5.);
      color = mix(mix(albedo * .50, WATERC, 1. - exp(-depth / WDEPTH)),
                  reflected * (.62 + .38 * vis), fres) +
              vec3(.9, .78, .56) * pow(max(dot(refl, sun), 0.), 1000.) * vis;
      color = mix(albedo * illum * .73, color, band(0., WDEPTH * .12, depth));
    }
    float haze = 1. - exp(-t / HAZE);
    color = mix(color, sky(vec3(v.x, .025, v.z), sun) * .89, haze);
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 2200. : 900.), sat(depth / WDEPTH), t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
