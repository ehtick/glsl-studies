#version 300 es
precision highp float;
precision highp int;

// Dissolution leaves residual towers. Their skirts overlap by maximum elevation, not a nearest-ID
// switch. World coordinates in metres; +Y up. See terrain/README.md.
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
const float UNIT = 60., FAR = 2600., SLOPE = 10.0, HAZE = 3000.;
// Absolute survey anchors: foliage changes must not lift the camera.
const vec3 EYE = vec3(-57, 96.26, 252), LOOK = vec3(32, 24.55, 5);
const vec3 CLOSE = vec3(-48, 8.71, 169), CLOOK = vec3(-11, 13.62, 88);
const vec3 REVERSE = vec3(32, 61.04, -130), RLOOK = vec3(-24, 11.52, 70);
const vec3 SUN = vec3(-.71, .57, -.41);
float height(vec2 p) {
  vec2 a = p / 143.;
  vec2 warp =
      .105 * vec2(sin(p.y * .033) + .42 * sin(p.x * .071), sin(p.x * .039) + .4 * sin(p.y * .087));
  vec2 siteSpace = a + warp;
  vec2 tile = floor(siteSpace);
  float tower = 0.;
  for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++) {
      vec2 k = tile + vec2(i, j);
      float seed = hash(k);
      vec2 d = siteSpace - (k + .11 + .78 * vec2(seed, hash(k + 37.)));
      d = R * d;
      float r = length(d * vec2(.86 + .70 * hash(k + 8.), .83 + .44 * seed)) / (.23 + .17 * seed);
      float shape = (1. - band(.41, 1.17, r)) * .61 + .39 * exp(-sq(r * 1.41));
      tower = max(tower, (39. + 90. * seed) * shape);
    }
  float crest = band(7., 52., tower);
  float ribs = crest > 0. ? ridge(p * vec2(.11, .064)) : 0.;
  float litter =
      tower < 5. ? (1. - band(3., 5., tower)) * .32 * ridge(p * .91) * band(.29, .64, n(p * .032))
                 : 0.;
  return tower + crest * (7.8 * ribs + 4.2 * fb(p * .059)) + litter + 2.3 * fb(p * .041) -
         2.1 * band(.47, .67, n(p * .019));
}
// Intersect wood separately from the terrain. The same primitives block sunlight.
void twig(vec3 ro, vec3 rd, vec3 a, vec3 b, float radius, inout float best, inout vec3 norm) {
  vec3 e = b - a, o = ro - a;
  float c = dot(rd, e), ee = dot(e, e);
  float u = clamp((dot(e, o) - c * dot(rd, o)) / max(.00001, ee - c * c), 0., 1.);
  vec3 d = o - u * e;
  float t = -dot(rd, d), disc = radius * radius - dot(d + t * rd, d + t * rd);
  if (disc > 0.) {
    t -= sqrt(disc);
    if (t > .001 && t < best) {
      best = t;
      norm = normalize(d + t * rd);
    }
  }
}
void spray(vec3 ro, vec3 rd, vec3 c, vec3 radii, inout float best, inout vec3 norm) {
  vec3 o = (ro - c) / radii, r = rd / radii;
  float a = dot(r, r), b = dot(o, r), disc = b * b - a * (dot(o, o) - 1.);
  if (disc <= 0.)
    return;
  float t = (-b - sqrt(disc)) / a;
  if (t <= .001 || t >= best)
    return;
  vec3 p = ro + t * rd;
  float leaves = fb(p.xz * 5.7 + p.y * vec2(2.1, -2.8));
  // Cluster cores are dense. The thin perimeter is porous, not a solid skirt.
  if (leaves < .52 - .33 * sqrt(disc / a))
    return;
  best = t;
  norm = normalize((p - c) / (radii * radii));
}
bool trees(vec3 ro, vec3 rd, inout float best, out vec3 norm, out float wood) {
  norm = vec3(0, 1, 0);
  wood = 0.;
  float start = 0., stop = min(best, 520.);
  if (abs(rd.y) > .00001) {
    vec2 slab = (vec2(-3., 10.) - ro.y) / rd.y;
    start = max(start, min(slab.x, slab.y));
    stop = min(stop, max(slab.x, slab.y));
  } else if (ro.y < -3. || ro.y > 10.)
    return false;
  if (start >= stop)
    return false;
  vec2 cell = floor((ro.xz + (start + .0001) * rd.xz) / 8.);
  vec2 signRay = sign(rd.xz), delta = 8. / max(abs(rd.xz), vec2(.000001));
  vec2 edge = (cell + step(vec2(0.), rd.xz)) * 8.;
  vec2 crossing = vec2(abs(rd.x) > .000001 ? (edge.x - ro.x) / rd.x : 1e9,
                       abs(rd.z) > .000001 ? (edge.y - ro.z) / rd.z : 1e9);
  for (int j = 0; j < 96; j++) {
    float seed = hash(cell), grove = n(cell * .24);
    if (seed < .10 + .89 * band(.20, .74, grove)) {
      vec2 root = (cell + .34 + .32 * vec2(hash(cell + 21.), hash(cell - 7.))) * 8.;
      vec2 ray = ro.xz + rd.xz * clamp(dot(root - ro.xz, rd.xz) / max(.000001, dot(rd.xz, rd.xz)),
                                       start, stop);
      if (dot(ray - root, ray - root) < 7.29) {
        float y = height(root);
        if (y < 3.8) {
          float size = .52 + .57 * hash(cell + 4.);
          vec3 base = vec3(root.x, y - .17, root.y);
          vec3 local = (ro - base) / size,
               fork = vec3(.27 * cos(seed * 17.), 1.4 + 1.2 * seed, .21 * sin(seed * 11.));
          float limit = best / size, h = limit, bark;
          wood = 1.;
          twig(local, rd, vec3(0), fork, .10, h, norm);
          for (int k = 0; k < 5; k++) {
            float a = 6.28318 * seed + 2.39996 * float(k), lift = .31 * float(k);
            vec3 end =
                fork + vec3(cos(a) * (1.36 - .10 * lift), .58 + lift, sin(a) * (1.36 - .10 * lift));
            vec3 joint = fork * (.57 + .083 * float(k)),
                 side = mix(joint, end, .65) + vec3(.13, .39, -.12);
            bark = h;
            twig(local, rd, joint, end, .055, h, norm);
            twig(local, rd, mix(joint, end, .46), side, .032, h, norm);
            if (h < bark)
              wood = 1.;
            bark = h;
            spray(local, rd, end, vec3(.78, .35, .66), h, norm);
            spray(local, rd, side, vec3(.64, .36, .60), h, norm);
            if (h < bark)
              wood = 0.;
          }
          if (h < limit) {
            best = h * size;
            return true;
          }
        }
      }
    }
    if (min(crossing.x, crossing.y) > stop)
      break;
    if (crossing.x < crossing.y) {
      cell.x += signRay.x;
      crossing.x += delta.x;
    } else {
      cell.y += signRay.y;
      crossing.y += delta.y;
    }
  }
  return false;
}
vec3 material(vec3 p, vec3 N, float px) {
  vec2 q = p.xz;
  float cl = fb(q * .63 + p.y * .21), drip = fb(vec2((q.x + q.y) * .26, p.y * .045));
  float cover = band(.20, .69, N.y + .44 * (cl - .5) + .20 * N.z);
  float grove = band(.30, .68, n(q * .030));
  float plainFloor = 1. - band(4., 12., p.y);
  vec3 foliage = mix(vec3(.016, .056, .023), vec3(.148, .239, .086), cl * cl + .22 * fb(q * .08));
  foliage = mix(foliage, vec3(.16, .209, .089), plainFloor * (.71 - .63 * grove));
  vec3 stone = mix(vec3(.114, .145, .138), vec3(.52, .52, .415), drip);
  return mix(stone, foliage, max(cover, plainFloor));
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
  q = R * q * vec2(.73, 1.42) + vec2(24., 9.);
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
  float grade = 0., ceiling = 151.;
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
    albedo *= 1. + .38 * band(.42, .89, normal.y) * clasts(q, .34, footprint);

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
    if (p.y < 9.) {
      float distanceToSun = 32., bark;
      vec3 leafNormal;
      if (trees(p + .06 * sun, sun, distanceToSun, leafNormal, bark))
        vis *= mix(.41, 1., band(390., 510., t));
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
  vec3 leafNormal;
  float wood, treeT = hit ? t : FAR;
  if (trees(eye, v, treeT, leafNormal, wood)) {
    vec3 leaf = eye + treeT * v;
    float fleck = fb(leaf.xz * 3.7 + leaf.y * .91);
    vec3 pigment = mix(vec3(.032, .079, .029), vec3(.18, .235, .076), fleck);
    pigment = mix(pigment, vec3(.115, .082, .048), wood);
    float light = max(0., dot(leafNormal, sun));
    float shelter = 1.;
    for (int i = 0; i < 8; i++) {
      float reach = 1.2 * exp2(float(i));
      vec3 a = leaf + reach * sun;
      shelter = min(shelter, band(-.5, .5, a.y - height(a.xz)));
    }
    vec3 lit =
        pigment * (vec3(.36, .41, .43) + shelter * (.20 + .94 * light) * vec3(1.12, 1., .83));
    float reveal = 1. - band(390., 510., treeT);
    if (uDebug == 0)
      color = mix(color, mix(lit, sky(vec3(v.x, .025, v.z), sun), 1. - exp(-treeT / HAZE)), reveal);
    if (uDebug == 1)
      color = leafNormal * .5 + .5;
    if (uDebug == 2)
      color = vec3(0., .85, treeT / FAR);
  }
  fragColor = vec4(pow(max(color, 0.), vec3(1. / 2.2)), 1.);
}
