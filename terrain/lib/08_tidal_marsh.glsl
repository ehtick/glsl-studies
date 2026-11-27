#version 300 es
precision highp float;
precision highp int;

// Flood frequency follows platform elevation; tide moves the waterline, not the vegetation mask.
// World coordinates in metres; +Y up. See terrain/README.md.
uniform vec2 uResolution;
uniform int uView, uLight, uDebug;
uniform float uTide, uTime;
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
const float UNIT = 23., FAR = 1300., SLOPE = 3.6, HAZE = 2300., WAVE = 0.85, WDEPTH = 0.43;
const vec3 WATERC = vec3(.085, .146, .127);
const vec3 EYE = vec3(-15, 12, -22);
const vec3 LOOK = vec3(1, 0, 35);
const vec3 CLOSE = vec3(3, 1.4, -5);
const vec3 CLOOK = vec3(-2, 0, 19);
const vec3 REVERSE = vec3(15, 5, 94);
const vec3 RLOOK = vec3(-3, 0, -30);
const vec3 SUN = vec3(-.8, .38, -.4);
float creek(vec2 p) {
  p.x += 2.2 * (fb(p * .042) - .5);
  p.y += 2.8 * (fb(p * .037 + 8.) - .5);
  float axis = 6. * sin(.09 * p.y) + 3.4 * sin(.17 * p.y);
  float x = p.x - axis, a = abs(x);
  float trunk = a / (3.4 + 2.4 * band(-80., 90., p.y));
  float v = p.y + .72 * a + 2.5 * sin(.29 * a) + sign(x) * 8.;
  float k = floor(v / 24. + .5);
  float d = trunk;
  for (int j = -1; j <= 1; j++) {
    float id = k + float(j), g = v - 24. * id - 5. * (hash(vec2(id, sign(x))) - .5);
    float taper = 1. + .035 * a;
    float branch = abs(g) * taper / 2.8 + a * .012;
    float twig = abs(fract((a + .84 * g + 1.1 * sin(.54 * g)) / 9. + .5) - .5) * 9.;
    d = min(d, min(branch, twig * .85 + .18 * abs(g) + a * .018));
  }
  return d;
}
float height(vec2 p) {
  float d = creek(p);
  return -.86 + 1.65 * band(0., 1.85, d) + .22 * band(1., 3., d) * fb(p * .87) + .13 * fb(p * .19) +
         band(1.1, 2.2, d) * .17 * ridge(p * vec2(3.4, 1.9));
}
float water(vec2 p) { return .08 + .64 * clamp(uTide, -1., 1.); }
vec3 material(vec3 p, vec3 N, float px) {
  float f = fb(p.xz * 1.9);
  float grass = band(.52, .87, p.y + .20 * (f - .5));
  float wrack = fb(p.xz * .17);
  vec3 sward = mix(vec3(.115, .143, .044), vec3(.41, .322, .108), wrack + .33 * (f - .5));
  vec3 mud = mix(vec3(.115, .092, .067), vec3(.245, .198, .128), f) *
             (.57 + .43 * band(.04, .53, p.y - water(p.xz)));
  return mix(mud, sward, grass);
}
// Shelter and local density modulate the amount of resolved leaf litter or grass.
float blades(vec2 q, float px) {
  float clump = fb(q * 2.3);
  vec2 blade = vec2(q.x + .43 * q.y, q.y) * vec2(41., 9.);
  return (n(blade + 3. * clump) - .5) * (.4 + clump) * (1. - band(.007, .085, px));
}
vec3 sky(vec3 v, vec3 sun) {
  float y = max(.001, v.y);
  vec3 c = mix(vec3(.71, .79, .84), vec3(.115, .297, .56), pow(sat(y), .48));
  vec2 q = v.xz / (y + .048);
  q = R * q * vec2(.73, 1.42) + vec2(32., 9.);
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
  float grade = 0., ceiling = 1.6;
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
    albedo *= 1. + .8 * blades(q, footprint) * band(.55, .82, p.y);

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
      float amp = .30 * (1. - band(.12, .75, footprint / WAVE));
      vec3 wn = normalize(vec3(.032 * cos(phase) + .035 * (n(w * 2.) - .5), 1.,
                               .046 * cos(phase) + .026 * sin(w.y * 3.1 + uTime)) *
                          vec3(amp, 1., amp));
      vec3 refl = reflect(v, wn);
      vec3 reflected = sky(refl, sun);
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
