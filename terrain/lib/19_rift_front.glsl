#version 300 es
precision highp float;
precision highp int;

// Normal-fault footwall remnants stand between short incisions above coalescing fans.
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
const float UNIT = 42.0, FAR = 2600.0, SLOPE = 4.8, HAZE = 3900.0;
const vec3 EYE = vec3(-119.0, 58.6800575, -106.0);
const vec3 LOOK = vec3(14.0, 17.7045784, 36.0);
const vec3 CLOSE = vec3(-34.0, 8.8246708, -21.0);
const vec3 CLOOK = vec3(19.0, 23.5076942, 10.0);
const vec3 REVERSE = vec3(118.0, 91.8819733, 120.0);
const vec3 RLOOK = vec3(-64.0, 6.4812355, -30.0);
const vec3 SUN = vec3(-0.83, 0.53, -0.3);

float front(float z) {
  return 11. * sin(z * .013) + .045 * z + 8. * band(11., 48., z) - 6. * band(122., 151., z);
}
// Pick the adjacent outlets before joining their convex alluvial fans by maximum elevation.
vec3 blocks(vec2 p) {
  float x = p.x - front(p.y), k = floor(p.y / 79.);
  float gully = 2000., fan = 0., sed = 0.;
  for (int i = -2; i <= 2; i++) {
    float id = k + float(i), seed = hash(vec2(id, 8));
    float mouth = (id + .13 + .69 * seed) * 79.;
    float dx = max(0., -x), axis = mouth + dx * (seed - .5) * .54;
    float dy = p.y - axis, transverse = abs(dy);
    float radius = length(vec2(dx, dy * 1.13)), limit = 91. + 62. * seed;
    float lobes = 1. - band(2. + .32 * dx, 17. + .89 * dx, transverse);
    float fill = sq(max(0., 1. - radius / limit)) * lobes;
    float thread = exp(-sq((dy + .17 * dx * sin(seed * 12. + dx * .051)) / (1.4 + .027 * dx)));
    float split = abs(abs(dy + .14 * dx * sin(seed * 6. + dx * .046)) - (.10 + .16 * seed) * dx);
    float wash = exp(-sq(split / (1.1 + .032 * dx))) * band(3., 24., dx);
    fan = max(fan, (7. + 9. * seed) * fill * (1. - .22 * thread - .23 * wash));
    sed = max(sed, lobes * (1. - band(.67, 1., radius / limit)));
    float crease = abs(p.y - mouth - (.27 * sin(seed * 5. + x * .019) + .11) * max(0., x));
    gully = min(gully, crease);
  }
  float ramp = band(-7., 118., x) * (116. + 50. * fb(p * .014));
  float facet = min(ramp, (.70 + .32 * sin(.038 * p.y)) * max(0., x) + 1.32 * gully);
  float notch = exp(-sq(gully / (4. + .20 * max(0., x)))) * band(-3., 75., x) * 48.;
  return vec3(max(0., facet - notch) + fan * (1. - band(0., 18., x)),
              sed * (1. - band(-1., 16., x)), gully);
}
float height(vec2 p) {
  vec3 b = blocks(p);
  float x = p.x - front(p.y);
  float joint = abs(fract(.089 * p.y + .034 * p.x + .012 * b.x + .15 * n(p * .061)) - .5);
  float outcrop = band(3., 46., x);
  float offset = 7. * band(31., 47., p.y) - 5. * band(123., 145., p.y);
  float scree = band(0., 11., x) * (1. - band(23., 53., x)) * band(2., 16., b.z);
  return b.x + scree * (2.9 * n(p * .41) + 1.1) + 1.4 * fb(p * .23) +
         outcrop * (offset + 7. * ridge(p * .062) - 2.5 * exp(-13. * joint)) +
         band(220., 540., abs(x)) * 48. * fb(p * .008);
}
vec3 material(vec3 p, vec3 N, float px) {
  vec3 b = blocks(p.xz);
  float runoff = fb(p.xz * vec2(.045, .29));
  vec3 fan = mix(vec3(.25, .182, .111), vec3(.49, .361, .216), runoff);
  vec3 bed = mix(vec3(.148, .125, .099), vec3(.41, .342, .247),
                 fb(vec2(p.y * .10 + p.x * .038, p.z * .033)));
  vec3 steppe = mix(vec3(.123, .143, .075), vec3(.281, .253, .151), fb(p.xz * .28));
  return mix(mix(steppe, bed, band(.04, .32, 1. - N.y)), fan, b.y * (.74 + .23 * runoff));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(57., 19.);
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
  float grade = 0.0, ceiling = 260.0;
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
