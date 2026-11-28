#version 300 es
precision highp float;
precision highp int;

// Abrasion preserves blunt windward rock noses and excavates parallel lee corridors.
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
const float UNIT = 14.0, FAR = 1100.0, SLOPE = 4.8, HAZE = 1900.0;
const vec3 EYE = vec3(43.0, 13.4878054, 57.0);
const vec3 LOOK = vec3(-8.0, 1.2001320, 1.0);
const vec3 CLOSE = vec3(19.0, 3.6028333, 27.0);
const vec3 CLOOK = vec3(-4.0, 1.4553230, 5.0);
const vec3 REVERSE = vec3(-26.0, 15.6944380, 30.0);
const vec3 RLOOK = vec3(12.0, 1.6810089, 5.0);
const vec3 SUN = vec3(-0.6, 0.5, -0.67);

// In wind coordinates +Y is downwind. Each residual occupies one irregular row segment.
float fin(vec2 p) {
  vec2 a = R * p;
  a.x += 3.9 * sin(.072 * a.x) + 1.7 * sin(a.y * .053) + 2.8 * sin(a.y * .019) +
         2.7 * (n(a * .034) - .5);
  float row = floor(a.x / 14.);
  float period = 39. + 29. * hash(vec2(row, 19));
  float along = a.y + hash(vec2(row, 6)) * 67.;
  vec2 id = vec2(row, floor(along / period));
  float seed = hash(id);
  float t = sat((fract(along / period) - .05 - .11 * seed) / (.64 + .18 * hash(id - 59.)));
  float nose = band(0., .09 + .16 * seed, t),
        taper = (1. - band(.48 + .34 * seed, 1., t)) * mix(1., 1. - .55 * t, seed);
  float halfW = (2.6 + 2.4 * seed) * (.15 + .85 * taper) * (.83 + .17 * sin(7. * t + seed * 4.));
  float lateral = abs(mod(a.x, 14.) - (5.8 + 2.6 * hash(id + 41.)) - .83 * sin(t * 4.));
  float crosscut = 1. - band(.08, 1., lateral / halfW);
  float eroded = band(.28, .79, hash(id + 14.) * .55 + .45 * n(p * .028));
  return (2.5 + 9.5 * seed) * nose * taper * crosscut * eroded;
}
float height(vec2 p) {
  float h = fin(p);
  vec2 a = R * p;
  float flute = ridge(a * vec2(.95, .095));
  float farR = band(170., 430., length(p)) * 26. * fb(p * .015);
  return h + band(.4, 3., h) * (1.1 * flute + .29 * ridge(a * .83)) + farR + 1.2 * fb(p * .071);
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 a = R * p.xz;
  float h = fin(p.xz);
  float bed = fb(vec2(p.y * .81 + a.x * .061, a.y * .062));
  float grooves = ridge(a * vec2(.95, .095));
  vec3 rock = mix(vec3(.205, .15, .108), vec3(.56, .405, .255), .60 * bed + .40 * grooves);
  vec3 lag = mix(vec3(.24, .196, .146), vec3(.48, .341, .216), fb(a * .74));
  return mix(lag, rock, band(.1, 1.8, h));
}

vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(48., 16.);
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
  float grade = 0.0, ceiling = 68.0;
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
