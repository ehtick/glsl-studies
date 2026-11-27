#version 300 es
precision highp float;
precision highp int;

// Glacial abrasion and plucking: a hanging notch interrupts the east wall of the main trough.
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
float sq(float a) { return a * a; }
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
const float UNIT = 125., FAR = 6500., SLOPE = 4.8, HAZE = 10500.;
const vec3 EYE = vec3(-165, 65.54, -430);
const vec3 LOOK = vec3(80, 83.06, 990);
const vec3 CLOSE = vec3(-295, 65.86, -310);
const vec3 CLOOK = vec3(-250, 77.81, -140);
const vec3 REVERSE = vec3(280, 242.64, 1230);
const vec3 RLOOK = vec3(-60, 6.17, -250);
const vec3 SUN = vec3(.73, .54, -.41);
float axis(vec2 p) { return 140. * sin(p.y * .0018) + 62. * sin(.004 * p.y + .5); }
float distanceWall(vec2 p) { return abs(p.x - axis(p)); }
// Two connected thalwegs round a gravel lens where the valley widens.
// x: normalised distance to bed, y: bar thickness, z: floodplain influence.
vec3 alluvium(vec2 p, float lateral) {
  float bend = sin(.018 * p.y);
  float x = lateral - 20. * bend - 7. * sin(.039 * p.y + .7);
  float spread = band(.13, .82, sin(.011 * p.y - .55)) * (17. + 4. * bend);
  float width = 4.8 + 2.6 * sin(.024 * p.y + .4);
  float channel = min(abs(x + .27 * spread) / width, abs(x - spread) / (width * .62));
  float bar = band(1., 9., spread) * exp(-sq((x - .33 * spread) / (2. + .47 * spread)));
  return vec3(channel, bar, 1. - band(1., 3.2, channel));
}
// Shallow gravel sills lift the connected bed above the local saturation
// level. The channel continues across a dry sill even where its wet mark ends.
float riffleFill(vec2 p) {
  return band(.31, .68, n(vec2(.024 * p.y + .010 * p.x, 5.9)) + .12 * sin(.082 * p.y));
}
float forest(vec2 p, float x, vec3 wash) {
  return (1. - max(wash.z, wash.y)) * (1. - band(90., 200., x)) * band(.36, .60, fb(p * .016));
}
float height(vec2 p) {
  float lateral = p.x - axis(p), x = abs(lateral);
  float u = smoothstep(65., 700., x);
  float spur = fb(p * .0026) * .9 + .42;
  float flank = u * (400. + 390. * ridge(p * .0021)) * spur;
  float hanging = 195. + .15 * max(0., p.x) + .003 * sq(p.y - 670. - .36 * p.x);
  if (p.x > 0.)
    flank = min(flank, hanging);
  float end = band(1700., 3450., p.y) * (230. + 530. * ridge(p * .003));
  float apron = band(88., 180., x) * (1. - band(280., 430., x));
  float talus = 0.;
  if (apron > 0.) {
    vec3 block = cells(p / 3.2);
    talus = apron * (1. - band(.03, .42, block.x)) * (.5 + 1.5 * block.z);
  }
  vec3 wash = alluvium(p, lateral);
  float trees = x < 200. ? forest(p, x, wash) : 0.;
  float crown = 0.;
  if (trees > .001) {
    vec3 tree = cells(p / 6.3);
    float branches = ridge(p * .79) + .32 * n(p * 3.1);
    crown = trees * (1.4 + 2.5 * tree.z) * branches * (1. - band(.04, .68, tree.x));
  }
  float fill = wash.z > 0. ? riffleFill(p) : 0.;
  float bedLift = exp(-sq(wash.x)) * (1.72 * fill - 1.03);
  float floorRelief = mix(5. * fb(p * .024), 1.1 + bedLift, wash.z);
  return crown + 1.7 * wash.y + talus + flank + end + .025 * p.y + floorRelief +
         u * (69. * ridge(p * .012) + 18. * ridge(p * .05));
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 q = p.xz;
  float f = fb(q * .034), str = fb(vec2(q.x * .059 + p.y * .07, q.y * .018));
  float cliff = band(.18, .47, 1. - N.y + .20 * (f - .5));
  vec3 wall = mix(vec3(.12, .128, .126), vec3(.40, .38, .33), str);
  float debris = band(80., 300., distanceWall(q) + 85. * f) * (1. - cliff);
  vec3 turf = mix(vec3(.085, .104, .046), vec3(.23, .204, .10), f);
  float lateral = q.x - axis(q);
  vec3 wash = alluvium(q, lateral);
  float fill = riffleFill(q);
  float gravel = sat(wash.y + wash.z * (.29 + .36 * f + .48 * fill));
  float cobbles = n(q * .72) * (1. - band(.24, 1.6, px));
  turf =
      mix(turf, mix(vec3(.14, .129, .108), vec3(.47, .413, .319), .56 * f + .44 * cobbles), gravel);
  float damp = (1. - fill) * (1. - band(.13, .88, wash.x)) * (1. - wash.y);
  turf *= 1. - .39 * damp;
  turf = mix(turf, mix(vec3(.034, .069, .041), vec3(.099, .145, .068), fb(q * .45)),
             forest(q, abs(lateral), wash));
  vec3 scree = mix(vec3(.13, .12, .10), vec3(.38, .34, .27), ridge(q * .42));
  float snow = band(540., 620., p.y + 95. * f - 240. * (1. - N.y));
  return mix(mix(mix(turf, scree, debris), wall, cliff), vec3(.80, .85, .87), snow);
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
  q = R * q * vec2(.73, 1.42) + vec2(4., 9.);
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
  float grade = .025, ceiling = 1780.;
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
    if (!uReference && i == 899)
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
    float apron = band(90., 260., distanceWall(q)) * (1. - band(330., 550., distanceWall(q)));
    albedo *= 1. + 1.3 * apron * clasts(q, 1.45, footprint);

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
      color = vec3(float(steps) / (uReference ? 2200. : 900.), 0., t / FAR);
  } else if (uDebug == 2)
    color = t < FAR ? vec3(1, 0, 1) : vec3(0);
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
