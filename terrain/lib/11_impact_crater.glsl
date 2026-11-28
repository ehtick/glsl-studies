#version 300 es
precision highp float;
precision highp int;

// Impact uplift, inward-slumped blocks and a downrange blanket on an older desert pavement.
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
const float UNIT = 52.0, FAR = 4200.0, SLOPE = 3.5, HAZE = 4600.0;
const vec3 EYE = vec3(-323.0, 213.3399353, -325.0);
const vec3 LOOK = vec3(7.0, -66.1420975, 32.0);
const vec3 CLOSE = vec3(-126.0, -26.3698769, -102.0);
const vec3 CLOOK = vec3(30.0, -22.8316059, 136.0);
const vec3 REVERSE = vec3(315.0, 117.6431732, 260.0);
const vec3 RLOOK = vec3(-80.0, -69.0541000, -30.0);
const vec3 SUN = vec3(-0.86, 0.53, -0.24);
float sq(float x) { return x * x; }

// Project onto a distorted rim. Evaluate azimuthal terms on its unit circle to avoid a seam.
vec2 rim(vec2 p) {
  vec2 a = p * vec2(1., 1.14);
  vec2 dir = a / max(length(a), .01);
  float r = length(a) / (255. + 19. * (n(dir * 3.6 + 6.) - .5) + 10. * dir.y);
  return vec2(r, dir.x);
}
float rays(vec2 p) {
  vec2 dir = p / max(.1, length(p));
  return .11 + .89 * sq(n(dir * 10.4 + 4.));
}
float height(vec2 p) {
  vec2 k = rim(p);
  float r = k.x;
  vec2 dir = p / max(.01, length(p));
  float blocks = n(p * .023);
  float edge = 36. + 12. * k.y + 10. * blocks;
  float slump = (.11 * n(dir * 4.9) + .04 * n(dir * 16.) - .066);
  float collapse = band(-.35, .55, dir.x - .64 * dir.y);
  float u = r + slump + collapse * .07 * sin(5. * dir.y + 9. * r);
  float bowl = -70. + 12. * band(.36, .59, u) + 30. * band(.55, .74, u) + 19. * band(.76, .89, u) +
               edge * band(.85, .99, r);
  float ray = rays(p), outside = max(r - 1., 0.);
  float fall = exp(-outside * (3.6 - 1.1 * k.y));
  float apron = (edge - 9.) * fall + (18. + 10. * k.y) * ray * outside * exp(-1.7 * outside);
  float wall = band(.44, .88, r) * (1. - band(.99, 1.46, r));
  float h = mix(bowl, apron, band(.968, 1.037, r));
  float rubble = 0.;
  if (r > .73 && r < 2.8) {
    vec3 c = cells(p / 5.3);
    rubble = (1. - band(.05, .36, c.x)) * (.4 + 2.1 * c.z) * ray * fall * band(.73, .99, r);
  }
  float drain = abs(p.y - .22 * p.x - 39. * sin(p.x * .005) - 54.);
  float scour = exp(-sq(drain / (4. + 2. * outside))) * band(1., 1.34, r) * exp(-outside * .8);
  return h + 5. * ray * fall * band(1., 1.21, r) - 4.6 * scour + rubble +
         10. * fb(p * .005) * band(1.4, 2.4, r) + wall * (4.3 * ridge(p * .085) + 3.4 * blocks) +
         1.3 * fb(p * .34) + band(2.9, 5.1, r) * 72. * sq(fb(p * .004));
}
vec3 material(vec3 p, vec3 N, float px) {
  float r = rim(p.xz).x;
  float sand = fb(p.xz * .069);
  vec3 dust = mix(vec3(.28, .183, .104), vec3(.52, .38, .216), sand);
  float eject = band(.92, 1.06, r) * exp(-max(0., r - 1.) * 1.6) * rays(p.xz);
  float scarp = band(.54, .75, r) * (1. - band(1., 1.26, r)) * band(.04, .30, 1. - N.y);
  vec3 bed = mix(vec3(.18, .12, .089), vec3(.46, .33, .22), fb(vec2(p.y * .32, p.z * .018)));
  return mix(mix(dust, vec3(.39, .348, .27), eject), bed, scarp) * (.86 + .28 * n(p.xz * .79));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(33., 11.);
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
  float grade = 0.0, ceiling = 155.0;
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
