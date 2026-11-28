#version 300 es
precision highp float;
precision highp int;

// An arcuate detachment scar feeds a confined track and a spreading hummocky debris tongue.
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
float sq(float x) { return x * x; }
float band(float a, float b, float x) { return smoothstep(a, b, x); }
const float UNIT = 30.0, FAR = 1500.0, SLOPE = 4.9, HAZE = 2050.0;
const vec3 EYE = vec3(-162.0, 135.9224243, -223.0);
const vec3 LOOK = vec3(0.0, 39.2449646, 24.0);
const vec3 CLOSE = vec3(20.0, 19.4010239, -119.0);
const vec3 CLOOK = vec3(0.0, 26.6856632, -68.0);
const vec3 REVERSE = vec3(42.0, 137.9784393, 137.0);
const vec3 RLOOK = vec3(-14.0, 22.3183231, -100.0);
const vec3 SUN = vec3(0.71, 0.56, -0.42);

float axis(float z) { return 12. * sin(.017 * z) + .095 * z; }
float mass(vec2 p) {
  float z = p.y, x = p.x - axis(z);
  float w = mix(43., 20., band(-105., 70., z)) * (.93 + .16 * sin(.036 * z));
  float offset = x + 4. * sin(z * .065);
  float banks = 1. + .24 * sin(z * .051 + sign(offset) * 1.7) + .13 * cos(z * .093 + .033 * x);
  float spread = 1. - band(.38, 1.25, abs(offset) / (w * banks));
  float toe = -173. + .014 * sq(x) + 16. * (n(p * .034) - .5);
  return spread * band(toe, toe + 27., z) * (1. - band(71., 110., z));
}
float scar(vec2 p) {
  vec2 a = (p - vec2(axis(109.), 116.)) / vec2(53., 69.);
  float failure = length(a) + .15 * (fb(p * .052) - .5) + .07 * sin(.14 * p.x + .065 * p.y);
  return (1. - band(.62, 1.07, failure)) * band(29., 86., p.y);
}
float substrate(vec2 p) {
  float steep = band(15., 181., p.y);
  float bed = (133. + 34. * fb(p * .012)) * steep + 26. * band(43., 116., abs(p.x - axis(p.y)));
  float wall = scar(p);
  float ledges = steep * (5. * ridge(p * .070) + 2.8 * fb(vec2(.16 * p.x, .04 * p.y)));
  return 4. + bed + ledges + 11. * fb(p * .024) - 38. * wall;
}
float clast(vec2 q) {
  vec2 i = floor(q);
  float seed = hash(i);
  vec2 d = fract(q) - (.39 + .22 * vec2(seed, hash(i + 9.)));
  vec2 v = (seed > .50 ? R * d : d.yx);
  float roof = min(.71 - .44 * v.x + .23 * v.y, 1. - max(abs(v.x) * 3.7, abs(v.y) * 3.1));
  vec2 edge = min(fract(q), 1. - fract(q));
  return band(0., .045, min(edge.x, edge.y)) * max(0., min(roof, 1.1 - abs(v.x + v.y) * 3.7)) *
         (seed * .76 + .24);
}
float height(vec2 p) {
  float m = mass(p);
  float h = substrate(p);
  if (m > .0) {
    float travel = band(-153., 67., p.y);
    vec2 flow = vec2(p.x - axis(p.y), p.y);
    float hummock = fb(flow * vec2(.073, .039));
    float quarry = n(flow * .044);
    float coarse = clast(R * p / 8.1);
    float slabs = (1.2 + 4.8 * travel) * coarse * band(.22, .67, quarry) +
                  (.74 + 1.3 * travel) * clast(p / 3.65) +
                  (.66 - .34 * travel) * clast(R * p / 1.3);
    h += m * (3. + 12.8 * sq(hummock) + slabs * (.62 + 1.40 * travel) + 1.3 * fb(p * .18));
  }
  return h + 1.35 * ridge(p * .15);
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 q = p.xz;
  float m = mass(q), fresh = scar(q);
  float slab = clast(R * q / 8.1) * band(.22, .67, n(vec2(q.x - axis(q.y), q.y) * .044));
  vec3 parent = mix(vec3(.165, .157, .151), vec3(.43, .407, .353),
                    fb(vec2(p.y * .14 + p.x * .038, p.z * .062)));
  vec3 matrix = mix(vec3(.21, .186, .145), vec3(.39, .35, .279), fb(q * .55));
  vec3 debris = mix(matrix, parent, band(.05, .23, slab));
  vec3 slope = mix(vec3(.09, .142, .077), vec3(.28, .275, .158), fb(q * .16));
  return mix(mix(slope, parent, sat(.93 * fresh + band(.11, .37, 1. - N.y))), debris, m);
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(60., 20.);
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
  float grade = 0.0, ceiling = 218.0;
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
