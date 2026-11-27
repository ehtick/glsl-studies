#version 300 es
precision highp float;
precision highp int;

// Differential erosion: measure bedding in a tilted datum, independently of valley distance.
// World coordinates in metres; +Y up. See terrain/README.md.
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
const float UNIT = 70., FAR = 2800., SLOPE = 5.0, HAZE = 5100.;
const vec3 EYE = vec3(-117, 81.78, -168);
const vec3 LOOK = vec3(32, 33.62, 220);
const vec3 CLOSE = vec3(-42, 40.44, -105);
const vec3 CLOOK = vec3(-85, 112.83, -10);
const vec3 REVERSE = vec3(118, 146.96, 367);
const vec3 RLOOK = vec3(-63, 105.39, 35);
const vec3 SUN = vec3(-.75, .61, -.35);
float trunk(float z) { return 54. * sin(z * .012) + 23. * sin(z * .025 + .8); }
float incision(vec2 p) {
  float mainD = abs(p.x - trunk(p.y));
  float g = abs(p.y - 125. - p.x * .62 - 14. * sin(.075 * p.x));
  float side = g * .94 + 18. + .31 * abs(p.x - trunk(p.y));
  return min(mainD, side);
}
float bed(vec2 p) { return .045 * p.x + 3. * sin(.016 * p.y); }
// Two oblique joint sets terminate across softer partings. Distance follows
// the fracture plane, not the screen or the normal of the face it crosses.
float spall(vec2 q, float z) {
  float a = dot(q, vec2(.072, .111)) + z * .016;
  float b = dot(q, vec2(-.123, .047)) - z * .022;
  float da = abs(fract(a + .13 * sin(.34 * b)) - .5) * 7.5;
  float db = abs(fract(b + .09 * sin(.58 * a)) - .5) * 6.9;
  float joint = min(da, db);
  float broken = band(.32, .64, n(vec2(a * .35, z * .095)));
  return broken * (1. - band(.04, 1.25, joint));
}
float height(vec2 p) {
  float d = max(0., incision(p) - 13. + 9. * fb(p * .07));
  float h = 120. * (1. - exp(-d / 75.));
  float z = h - bed(p);
  // Resistant packages separated by recessive intervals, not a repeating staircase.
  float runnel = n(vec2(.065 * p.y + .034 * p.x, .017 * z));
  float cut = band(.47, .80, runnel);
  float horizon = z - 2.4 * cut;
  float scarps = 6. * band(14., 18., horizon) + 14. * band(29., 36., horizon) +
                 4. * band(48., 50., horizon) + 10. * band(55., 60., horizon) +
                 18. * band(76., 85., horizon) + 9. * band(98., 102., horizon);
  float exposure = band(8., 35., d);
  float surface = bed(p) + .53 * z + scarps + .47 * min(z, 4.);
  float exposed = exposure * band(1., 6., scarps);
  return surface + .013 * p.y + 1.8 * fb(p * .21) + exposure * (2.8 * ridge(p * .12) - 3.4 * cut) -
         .89 * exposed * spall(p, surface - bed(p));
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 q = p.xz;
  float z = p.y - bed(q) - .013 * p.z;
  float bedrock = fb(vec2(z * .27, p.x * .019)) + .12 * sin(z * 1.3);
  vec3 face = mix(vec3(.21, .072, .039), vec3(.65, .326, .168), bedrock);
  float silt =
      band(34., 35.5, z) * (1. - band(37., 40., z)) + band(67., 70., z) * (1. - band(74., 75., z));
  face = mix(face, vec3(.58, .42, .29), .61 * silt);
  float seep = band(.49, .77, n(vec2(.065 * q.y + .034 * q.x, .017 * z)));
  float varnish = band(.43, .70, fb(vec2(q.x * .18 + q.y * .12, z * .026)));
  face *= 1. - (.13 + .32 * seep) * varnish;
  return mix(face, mix(vec3(.29, .173, .099), vec3(.53, .369, .226), fb(q * .46)),
             band(.83, .99, N.y));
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
  q = R * q * vec2(.73, 1.42) + vec2(12., 9.);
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
  float grade = .013, ceiling = 160.;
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
    // Chips retreat into the face, not vertically into the bedding. Resolve
    // the local fracture bevel only when it spans enough of a pixel.
    float bevel = (1. - band(.68, .92, normal.y)) * (1. - band(.35, 1.2, footprint));
    if (bevel > .001) {
      float z = ground - bed(q) - .013 * q.y;
      float cut = spall(q, z), e = max(.12, footprint);
      vec3 grad = (vec3(spall(q + vec2(e, 0), z), spall(q, z + e),
                        spall(q + vec2(0, e), z)) - cut) / e;
      normal = normalize(normal + .32 * bevel * (grad - dot(grad, normal) * normal));
      albedo *= 1. - .15 * cut * bevel;
    }
    float grain = fb(q / (UNIT * .027));
    float bumpScale = UNIT * .025;
    vec2 b = q / bumpScale + vec2(p.y / bumpScale * .65, 0.);
    float fade = 1. - band(.12, .8, footprint / bumpScale);
    normal = normalize(
        normal +
        fade * .22 * vec3(n(b + .1) - n(b - .1), 0., n(b + vec2(.1, -.1)) - n(b - vec2(.1, -.1))));
    albedo *=
        .88 + .19 * grain + .12 * (n(b * 6.) - .5) * (1. - band(.03, .18, footprint / bumpScale));
    albedo *= 1. + .68 * band(.78, .98, normal.y) * clasts(q, .24, footprint);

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
