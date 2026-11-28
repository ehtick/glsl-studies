#version 300 es
precision highp float;
precision highp int;

// Chimneys precipitate on fissured basalt. The only direct light is a vehicle lamp.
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
const float UNIT = 2.0, FAR = 66.0, SLOPE = 7.0, HAZE = 28.0;
const vec3 EYE = vec3(-4.8, 4.8659048, -6.4);
const vec3 LOOK = vec3(0.2, 3.2017798, 1.2);
const vec3 CLOSE = vec3(-2.9, 3.5605185, -4.1);
const vec3 CLOOK = vec3(0.0, 2.7545671, 0.0);
const vec3 REVERSE = vec3(6.0, 5.4255805, 9.6);
const vec3 RLOOK = vec3(-0.2, 5.8901906, 0.6);
const vec3 SUN = vec3(-0.62, 0.62, -0.49);
float sq(float x) { return x * x; }

float basement(vec2 p) {
  float pillow = ridge(R * p * vec2(.58, .84));
  return .86 * pillow + .74 * fb(p * .16) + .23 * fb(p * 2.1);
}
float pipe(vec2 p, vec2 center, float radius, float h) {
  vec2 d = (p - center) / radius;
  float r = length(d), az = atan(d.y, d.x + .00001);
  float outline = 1. + .09 * sin(3. * az) + .056 * cos(5. * az + radius);
  r /= outline;
  float apron = .21 * h * exp(-sq(r * .72));
  float shell = (1. - band(.45, .97, r)) * .46 + .54 * exp(-sq(r * 1.54));
  float bore = .39 * exp(-sq(r / .225));
  return apron + h * (shell - bore);
}
float sulfide(vec2 p) {
  vec2 a = p - vec2(.18 * sin(.9 * p.y), 0);
  float main = pipe(a, vec2(0), 1.14, 3.65);
  main = max(main, pipe(a, vec2(-1.13, .41), .48, 2.46));
  main = max(main, pipe(a, vec2(.89, .72), .47, 2.03));
  main = max(main, pipe(a, vec2(-.62, -.77), .38, 1.48));
  float other = pipe(p, vec2(3.7, 6.4), 1.15, 3.05);
  other = max(other, pipe(p, vec2(4.7, 6.7), .62, 1.8));
  float back = pipe(p, vec2(-3.4, 11.1), 1.15, 2.86);
  return max(main, max(other, back));
}
float height(vec2 p) {
  float sulf = sulfide(p);
  float crust = 0.;
  if (sulf > .06) {
    float mask = band(.06, .65, sulf);
    float collar = fract(sulf * 1.8 + .79 * n(p * 2.9));
    float ledge = band(.09, .33, collar) * (1. - band(.40, .96, collar));
    float broken = n(p * 5.8);
    crust = mask * (.13 + .16 * ledge * band(.23, .61, broken) + .21 * broken);
  }
  return basement(p) + sulf + crust;
}
vec3 material(vec3 p, vec3 N, float px) {
  float mineral = band(.13, .8, sulfide(p.xz));
  float bands = fb(vec2(p.y * 4.5 + p.x * .54, p.z * .83));
  vec2 wall = vec2(p.x + 1.45 * p.z, p.y);
  float pores = n(wall * 12. + n(wall * 3.));
  float broken = band(.28, .60, pores);
  vec3 basalt = mix(vec3(.074, .082, .076), vec3(.25, .229, .173), fb(p.xz * 1.36));
  vec3 chimney =
      mix(vec3(.054, .054, .049), vec3(.34, .295, .19), (.12 + .69 * bands) * (.40 + .60 * broken));
  float sulfate = band(.48, .68, bands) * broken * band(.52, .88, N.y);
  return mix(basalt, mix(chimney, vec3(.54, .505, .39), sulfate), mineral);
}
// Cross-section of the turbid jet expands as the current bends it away from the throat.
float plume(vec3 p) {
  float y = p.y - height(vec2(0.));
  if (y < 0. || y > 11.)
    return 0.;
  vec2 axis = vec2(.12 * y + .034 * y * y, .16 * y);
  float width = .20 + .12 * y;
  float puff = fb(p.xz * 1.4 + p.y * vec2(.83, -.59));
  return exp(-dot(p.xz - axis, p.xz - axis) / sq(width)) * (.45 + .65 * puff) * band(0., .45, y) *
         (1. - band(5., 11., y));
}

vec3 sky(vec3 v, vec3 sun) { return vec3(.006, .020, .024); }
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
  float grade = 0.0, ceiling = 12.0;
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
    vec3 lamp = eye + 3.2 * sun + vec3(0, .45, 0);
    vec3 toLamp = lamp - p;
    float ldist = length(toLamp);
    vec3 lightDir = toLamp / max(ldist, .001);
    float vis = 1.;
    float reach = UNIT * .015;
    for (int i = 0; i < 64; i++) {
      if (reach >= ldist)
        break;
      vec3 a = p + normal * max(.008, .45 * e) + lightDir * reach;
      float g = a.y - height(a.xz);
      vis = min(vis, sat(.5 + g / (UNIT * .003 + reach * .055)));
      if (vis < .001)
        break;
      reach += clamp(g * .57, reach * .095 + UNIT * .004, reach * .25 + UNIT * .032);
    }

    float lit = max(0., dot(normal, toLamp / max(.01, ldist)));
    float beam = band(.62, .96, dot(normalize(p - lamp), f));
    vec3 irradiance =
        vec3(.095, .13, .15) +
        (vec3(1.12, 1.07, .91) * lit * (.38 + .92 * beam) * vis) / (1. + .004 * ldist * ldist);
    color = mix(sky(v, sun), albedo * irradiance, exp(-t * .039));
    if (uDebug == 1)
      color = normal * .5 + .5;
    if (uDebug == 2)
      color = vec3(float(steps) / (uReference ? 2200. : 1500.), 0., t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  if (uDebug == 0) {
    float stop = min(hit ? t : FAR, 23.);
    float smoke = 0.;
    for (int k = 0; k < 32; k++) {
      vec3 a = eye + v * (float(k) + .5) * stop / 32.;
      smoke += plume(a) * stop / 32.;
    }
    color = mix(color, vec3(.025, .039, .039), 1. - exp(-1.25 * smoke));
    // Stationary marine snow; ray-plane tests in the dominant horizontal dimension.
    float vz = abs(v.z) > abs(v.x) ? v.z : v.x;
    float origin = abs(v.z) > abs(v.x) ? eye.z : eye.x;
    for (int i = 0; i < 16; i++) {
      float plane = floor(origin / .65) + (vz > 0. ? float(i + 1) : -float(i));
      float pt = (plane * .65 - origin) / (abs(vz) > .01 ? vz : .01);
      if (pt < 0. || pt > stop)
        break;
      vec3 a = eye + v * pt;
      vec2 uv = vec2(abs(v.z) > abs(v.x) ? a.x : a.z, a.y) * 2.6;
      vec2 cell = floor(uv) + plane;
      float seed = hash(cell);
      vec2 center = .15 + .7 * vec2(seed, hash(cell + 52.));
      float d = length(fract(uv) - center);
      if (seed < .83)
        continue;
      float rad = .007 + .012 * seed;
      float aa = max(.006, 2.6 * pt / uResolution.y);
      color +=
          vec3(.21, .26, .23) * max(0., 1. - d / (rad + aa)) * rad / (rad + aa) * exp(-pt * .22);
    }
  }
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
