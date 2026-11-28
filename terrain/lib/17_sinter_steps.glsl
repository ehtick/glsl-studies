#version 300 es
precision highp float;
precision highp int;

// Silica dams divert a descending sheet of spring water into shallow, level basins.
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
const float UNIT = 4.0, FAR = 185.0, SLOPE = 3.8, HAZE = 420.0;
const vec3 EYE = vec3(-7.0, 2.9720001, -12.0);
const vec3 LOOK = vec3(1.0, 0.8620000, 3.0);
const vec3 CLOSE = vec3(-2.6, 0.1220000, -3.4);
const vec3 CLOOK = vec3(1.0, 0.7620000, 2.4);
const vec3 REVERSE = vec3(8.0, 5.6219997, 18.0);
const vec3 RLOOK = vec3(0.0, -1.3484486, -10.0);
const vec3 SUN = vec3(-0.73, 0.55, -0.36);
float sq(float x) { return x * x; }

float station(vec2 p) {
  return p.y / 5.2 + .29 * sin(p.y * .25) + .13 * sin(.41 * p.y) +
         .49 * sin(.33 * p.x + .19 * p.y) + .26 * sin(.71 * p.x - .15 * p.y) +
         .44 * (fb(p * .24) - .5);
}
float corridor(vec2 p) { return abs(p.x - 2.8 * sin(.13 * p.y)) - (7.9 + 2.7 * sin(.17 * p.y)); }
float spill(vec2 p, float id) {
  float outlet = 2.8 * sin(.13 * p.y) + 4.8 * sin(1.78 * id + .8);
  return exp(-sq((p.x - outlet) / 1.12));
}
// Adjacent stages rise by at least .53 - 2*.19*sin(.955) - 2*.085*sin(.36) metres.
float stage(float k) { return .53 * k + .19 * sin(1.91 * k) + .085 * sin(.72 * k); }
float height(vec2 p) {
  float s = station(p), k = floor(s), f = fract(s);
  float foot = stage(k) - .235 + (stage(k + 1.) - stage(k)) * band(.74, .995, f);
  float notch = spill(p, floor(s + .5));
  float lip = (.30 + .12 * n(p * .57) - .18 * notch) *
              exp(-sq(min(f, 1. - f) / (.074 + .044 * n(p * .37))));
  float scallop = .044 * ridge(p * vec2(3.1, 1.2));
  float bank = band(-1., 3.9, corridor(p));
  float pool = foot + lip + scallop + .045 * fb(p * 1.1);
  float nativeHill =
      p.y * .102 + 2.4 + 2. * fb(p * .23) + band(14., 57., corridor(p)) * 5. * fb(p * .081);
  float outside = max(bank, band(47., 68., abs(p.y)));
  return mix(pool, nativeHill, outside);
}
float water(vec2 p) {
  float s = station(p), k = floor(s), f = fract(s);
  float gate = spill(p, k + 1.), u = band(.76, 1., f);
  return mix(stage(k), stage(k + 1.), u) + .032 - .26 * (1. - gate) * sin(3.14159 * u);
}
vec3 material(vec3 p, vec3 N, float px) {
  float s = station(p.xz), edge = abs(fract(s + .5) - .5);
  float wet = band(.14, .36, edge);
  float runoff = spill(p.xz, floor(s + .5));
  float fluting = ridge(p.xz * vec2(3.1, 1.2));
  vec3 opal = mix(vec3(.52, .411, .283), vec3(.84, .805, .69), fluting);
  float mat = wet * band(.31, .64, fb(p.xz * .74)) + runoff * (.22 + .46 * fluting);
  vec3 mineral = mix(opal, mix(vec3(.38, .192, .073), vec3(.59, .383, .13), fluting), sat(mat));
  return mix(mineral * .88, vec3(.24, .19, .14) * (.64 + .75 * fb(p.xz * .67)),
             band(.5, 4., corridor(p.xz)));
}
// Water stage is defined by the dam above.
vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(51., 17.);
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
  float grade = 0.10192307692307692, ceiling = 30.0;
  float rise = v.y - grade * v.z;
  float above = eye.y - grade * eye.z - ceiling;
  if (above > 0.)
    t = rise < 0. ? above / -rise : FAR + 1.;
  for (int i = 0; i < 3800; i++) {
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
      float s = station(q);
      float run = spill(q, floor(s + .5));
      float detail = 1. - band(.05, .4, footprint);
      vec3 wn = normalize(
          vec3(.009 * sin(q.x * 4. + q.y * 3. - uTime), 1., .013 * run * sin(q.y * 6. - uTime)) *
          vec3(detail, 1, detail));
      float path = depth / max(.67, -refract(v, wn, 1. / 1.333).y);
      vec3 trans = exp(-path * vec3(1.4, .78, .61));
      vec3 pool = albedo * illum * trans + vec3(.055, .284, .275) * (1. - trans);
      float fres = .026 + .85 * pow(1. - sat(dot(-v, wn)), 5.);
      color = mix(pool, sky(reflect(v, wn), sun), fres);
      color = mix(albedo * illum * .82, color, band(0., .055, depth));
    }
    float haze = 1. - exp(-t / HAZE);
    color = mix(color, sky(vec3(v.x, .025, v.z), sun) * .89, haze);
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 3800. : 1500.), sat(depth), t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
