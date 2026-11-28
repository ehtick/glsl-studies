#version 300 es
precision highp float;
precision highp int;

// A failed cone flank feeds several superposed tongues of block lava.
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
const float UNIT = 30.0, FAR = 2300.0, SLOPE = 4.0, HAZE = 3400.0;
const vec3 EYE = vec3(-155.0, 79.0399933, -275.0);
const vec3 LOOK = vec3(9.0, 32.1023941, -26.0);
const vec3 CLOSE = vec3(36.0, 14.1584702, -131.0);
const vec3 CLOOK = vec3(13.0, 64.0889893, -7.0);
const vec3 REVERSE = vec3(190.0, 117.2795105, 148.0);
const vec3 RLOOK = vec3(30.0, 20.8087711, -110.0);
const vec3 SUN = vec3(-0.74, 0.56, -0.37);

vec2 cone(vec2 p) {
  vec2 a = p * vec2(.95, 1.);
  float r = length(a);
  vec2 dir = a / max(r, .01);
  float breach = band(.58, .98, dot(dir, normalize(vec2(.26, -1.))));
  return vec2(r + 4. * sin(dir.x * 5.) + 5. * dir.x, breach);
}
float tongue(vec2 p, vec2 c, vec2 radii) {
  vec2 d = (p - c) / radii;
  return 1. - band(.86, 1.02, length(d));
}
float lava(vec2 p) {
  p.x -= .21 * (-p.y) + 12. * sin(.037 * p.y) + 3. * sin(.12 * p.y);
  p += 11. * (vec2(n(p * .078), n(p * .068 + 23.)) - .5);
  float feeder = tongue(p, vec2(0, -107), vec2(18, 102));
  float mid = tongue(p, vec2(15, -159), vec2(26, 78));
  float toes =
      max(tongue(p, vec2(-14, -179), vec2(21, 52)), tongue(p, vec2(36, -217), vec2(29, 57)));
  return max(feeder, max(mid, toes));
}
float height(vec2 p) {
  vec2 c = cone(p);
  float r = c.x;
  vec2 dir = p / max(length(p), .1);
  float chute = band(.45, .73, n(dir * 24. + .12 * sin(r * .062)));
  float apron = (9. + 18. * n(dir * 8.)) * exp(-abs(r - 164.) / 34.);
  float flank = max(0., (174. + 10. * n(dir * 7.) - r) * .56) + .34 * apron -
                1.45 * chute * band(48., 106., r) * (1. - band(152., 190., r));
  float crater = 34. + .86 * max(0., r - 9.);
  float pile = min(flank, crater) * (1. - .65 * c.y);
  float cover = lava(p), crust = 0.;
  if (cover > .001) {
    vec3 block = cells(R * p * vec2(.55, .39));
    float plate = min(1., block.y * 5.3);
    crust = 1.15 * plate + .76 * plate * (n(p * .85) - .5) + 2.2 * fb(p * .081) +
            .47 * abs(sin(p.x * .81 + p.y * .43)) * plate;
  }
  float mantle = band(3., 42., pile);
  float gutter = n(p / max(.1, length(p)) * 15.);
  return pile + cover * (2.4 + crust) + cover * (1. - cover) * 2.7 + 2.4 * fb(p * .062) +
         mantle * (3.8 * gutter + 1.6 * ridge(p * .095)) + .017 * p.y +
         band(300., 680., length(p)) * 60. * fb(p * .008);
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 c = cone(p.xz);
  float oxide = band(95., 38. + 95., 158. - c.x + 18. * fb(p.xz * .07));
  vec3 scoria =
      mix(vec3(.132, .10, .083), vec3(.36, .126, .064), oxide * (.5 + .43 * fb(p.xz * .19)));
  float crust = fb(p.xz * .9);
  vec3 basalt = mix(vec3(.032, .032, .032), vec3(.177, .155, .123), crust);
  float l = lava(p.xz);
  return mix(scoria, basalt, l) * (.81 + .36 * n(p.xz * 3.2));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(39., 13.);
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
  float grade = 0.017, ceiling = 180.0;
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
