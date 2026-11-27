// =============================================================================
// 08 · ferrofluid — Rosensweig (normal-field) instability of a magnetic fluid pool
// =============================================================================
// Physics. A ferrofluid (magnetite nano-particles in oil) in a dish over a disc
// magnet. Where the local normal field H exceeds the critical value Hc, the
// flat surface is unstable: magnetic pressure pulls fluid into a hexagonal
// lattice of peaks whose spacing is the capillary-gravity critical wavelength
//     λc = 2π·sqrt(σ/(ρ g))       (σ ≈ .025 N/m, ρ ≈ 1210 kg/m³ → λc ≈ 9.1 mm)
// The amplitude grows like sqrt(H²/Hc² − 1) above onset (supercritical branch
// of the bifurcation), the peaks align with the local field lines (they lean
// outward over the magnet rim, where the fringing field tilts), tips are
// rounded by surface tension, flanks are concave and run into smooth saddle
// valleys. Fluid drawn into the peaks lowers the level between them; the
// magnetic pressure (∝ H) raises a shallow mound over the magnet and the rest
// of the pool drops to conserve volume. At the dish wall the fluid climbs a
// capillary meniscus of height lc·sqrt(2(1 − sin θ)) (θ = contact angle,
// lc = λc/2π the capillary length). Field off → flat mirror pool + meniscus.
//
// Section through the pool (y up, r = distance from the magnet axis):
//
//          ▲  ▲ ▲ ▲  ▲          peaks: lattice lean along the field lines
//        _/ \/ V V \/ \_        tallest over the magnet, onset → 0 smoothly
//   ____/               \_____╮ level drop (volume) + meniscus at the wall
//   ─────────────────────────│ dish floor          ╭── wall r = poolRadius
//          ┌───────────┐       ← magnetDepth below the pool plane
//          │  magnet   │       disc, radius magnetRadius, axial, thickness T
//          └───────────┘
//
// Field. The axially magnetised disc magnet is a uniform side surface current
// (solenoid); it is integrated with 2-point Gauss–Legendre over the thickness:
// two circular current loops, each with the exact loop field
//     Bz = C/(2α²β)·[(a² − ρ² − z²)E(k²) + α²K(k²)]
//     Bρ = C z/(2α²βρ)·[(a² + ρ² + z²)E(k²) − α²K(k²)],   α²,β² = a²+ρ²+z² ∓ 2aρ
// with K, E from 4 AGM iterations (float error < 1e-6 for the clearances used).
// The field is evaluated on the plane level + .25·pitch (mid-height of small
// peaks). Only the normal component drives the instability; a tangential
// component partly stabilises it, modelled as H_eff² = Hz² + tangent·Hρ².
// Supercriticality R(r) = field · drive · H_eff(r)/H_eff(0).
//
// Profile. e = max(R² − 1, 0) smoothed at onset (e²/(e + onset), C1),
//     s = sqrt(e + .04) − .2            (sqrt branch, finite slope at onset)
//     A(r) = amp · pitch · s/(1 + ampSat·s) · wallFade
// Surface over a warped hexagonal lattice coordinate q (pitch units):
//     w = (cos k1·q + cos k2·q + cos k3·q + 1.5)/4.5,  |ki| = 4π/√3, 120° apart
//     h = base(r) + A(r)·(w^sharp − mean(w^sharp))
// w^sharp gives rounded tips, concave flanks and C∞ saddle valleys (no cells,
// no seams); subtracting the exact cell mean conserves volume locally.
// Lattice warp: rotation by swirl·r/poolRadius, smooth noise displacement
// (warp pitches at warpScale pitches), uniform crowding 1/(1 + crowd·(F − 1))
// where F = field·drive (peaks get denser at higher field).
// Lean: the lattice is sheared along the radial field tilt t(r) by height:
//     x_s = x − r̂ · t(r) · z(y),  z = C1 ramp of (y − level) clamped to [0, zcap]
// so peaks are true leaning 3D cones (the leeward flank may overhang).
//
// Coordinates & units. World units, y up, magnet axis at x = z = 0 of p, pool
// plane at y = level. Scene scale: 1 unit = 50 mm (pitch .182 = λc 9.1 mm).
// ferrofluidCriticalPitch(σ, ρ, g, metresPerUnit) converts fluid constants.
//
// Spec (FerrofluidSpec)                                         default  range
//   pitch         critical wavelength λc, world units             .182    [.05, .5]
//   field         magnet strength multiplier (draft parameter)    1.      [0, 2]   0 = flat pool
//   drive         H/Hc on the axis at field = 1                   1.5     [0, 3]
//   amp           peak height scale, pitch units                  1.      [0, 1.6]
//   ampSat        amplitude saturation (0 = pure sqrt branch)     .35     [0, 2]
//   sharp         tip sharpening exponent                         3.      [1, 6]
//   onset         onset smoothing in R² − 1 units                 .12     [0, 1]
//   tangent       tangential-field drive weight                   .35     [0, 1]
//   lean          field-line lean multiplier                      1.      [0, 2]
//   leanMax       max lean (tan of tilt)                          .5      [0, .8]
//   swirl         lattice rotation across the pool, radians       .3      [0, 1]
//   warp          lattice displacement, pitch units               .18     [0, .4]
//   warpScale     displacement wavelength, pitches                4.      [1.5, 10]
//   crowd         pitch reduction per unit (F − 1)                .1      [0, .3]
//   bulge         magnetic mound at H_eff(0), world units, ∝ H    .02     [0, .08]
//   level         undisturbed pool plane y, world                 .077
//   poolRadius    dish inner wall radius, world                   .78     > 2·pitch
//   contact       contact angle at the wall, degrees              35.     [0, 90]
//   magnetRadius  disc magnet radius, world                       .32     > 0
//   magnetThick   magnet thickness, world                         .2      > 0
//   magnetDepth   pool plane → magnet top face, world             .095    [.03, 1]
//   seed          lattice warp seed                               0.
//
// Result (FerroPeaks) — draft fields first, same meaning where possible:
//   h         surface height (world y) at this x (and lean height)
//   tip       tip mask 0..1 (w near 1 on supercritical peaks)
//   field     local H_eff / H_eff(0) × field  (draft: 0..1 field falloff)
//   id        peak id 0..1 (nearest lattice point; for subtle variation only)
//   lattice   warped lattice coordinate (pitch units, triangular basis)
//   fieldDir  unit field direction (world, at the pool plane)
//   amp       amplitude mask 0..1 (A / (amp·pitch), 0 where subcritical)
//   hc        local H/Hc  (supercritical where > 1)
//   lean      lean t (tan of the tilt, signed radial)
//   meniscus  meniscus rise mask 0..1 at the wall
//   rise      h − level (world)
//
// Distance. ferrofluidDist(p, s, out r) returns a conservative signed distance
// of the fluid solid {y < surface} (unbounded laterally and downward; clip it
// with the dish). f = y − h(x_s) is Lipschitz with
//   Lx = |base'| + |A'| + A·Lw·(1 + zcap·Gt),  Ly = A·Lw·|t|
//   Lw = sharp·w^(sharp−1)·2.84·J/pitch       (2.84 = max |∇q w| exactly)
//   J  = (1 + swirl·r/poolRadius)·(1 + 6·warp/warpScale)   (rotation × warp Jacobian)
//   d  = f / sqrt(Lx² + (1 + Ly)²)
// The bounds are LOCAL: A, w and t are maximised over the ball of radius |f|
// (A + |A'|·|f|, w + 2.84·J'·|f|/pitch) which contains the step, so valleys and
// the flat pool march fast while the peak flanks are honest. Radial slopes |A'|,
// |t'|, |t/r|, |bulge'| are maxima over the radial table (×1.5 Catmull-Rom
// margin). Recommended STEP_SCALE .9 (no hidden factor; the bound is exact).
//
// Cost. The radial profile (A, t, bulge, R) is tabulated once per pixel on 48
// knots (96 loop fields) in a global cache keyed on the spec, then read with
// Catmull-Rom (C1). A map call costs 3 cos + 1 vnoise pair + table lookups.
//
// Changes from the draft. The draft stamped a random-jittered staggered grid
// of max()-combined cones (creases at cell borders, needle tips, random
// per-cell heights, peaks straight up, swell independent of field, field just
// a Gaussian). Now: magnet field model, bifurcation envelope, hex three-wave
// lattice at λc, rounded tips/C∞ valleys, lean along field lines, volume
// conservation, meniscus. API: ferrofluidPeaks(vec2 p, float pitch, float
// field) still compiles and returns the default look (surface height at x);
// new FerrofluidSpec / ferrofluidSpec(), overloads taking a spec,
// ferrofluidDist(), ferrofluidField(), ferrofluidCriticalPitch().
// FerroPeaks keeps h, tip, field, id; `field` is now the local normalised
// field rather than a Gaussian.
//
// Known limitations. Single-valued pattern law (no hysteresis, no
// subcritical jump at onset); peaks do not interact with the wall beyond the
// amplitude fade; the field is the vacuum field of the magnet (no
// demagnetisation of the fluid, no field concentration in the peaks); the
// meniscus uses the exponential small-slope profile matched to the exact
// height (its slope at the wall is sqrt(2(1−sinθ)) instead of cot θ);
// lattice warp is a smooth deformation, not true dislocations; the field
// direction is sampled at one height.
// =============================================================================

struct FerroPeaks {
    float h; float tip; float field; float id;
    vec2 lattice; vec3 fieldDir; float amp; float hc; float lean; float meniscus; float rise;
};

struct FerrofluidSpec {
    float pitch, field, drive, amp, ampSat, sharp, tipRound, onset, tangent;
    float lean, leanMax, swirl, warp, warpScale, crowd, bulge;
    float level, poolRadius, contact;
    float magnetRadius, magnetThick, magnetDepth, seed;
};

FerrofluidSpec ferrofluidSpec() {
    return FerrofluidSpec(.182, 1., 1.6, 1.1, .5, 2.5, .08, .25, .35,
                          1., .4, .3, .18, 4., .1, .02,
                          .1, .78, 35.,
                          .5, .2, .095, 0.);
}

// λc = 2π sqrt(σ/(ρ g)) in world units. sigma N/m, rho kg/m³, g m/s², metresPerUnit > 0.
float ferrofluidCriticalPitch(float sigma, float rho, float g, float metresPerUnit) {
    return TAU * sqrt(max(sigma, 0.) / max(rho * g, 1e-6)) / max(metresPerUnit, 1e-6);
}

const int   FERROFLUID_N = 48;          // radial table knots over [0, poolRadius]
const float FERROFLUID_G1 = 5.93;       // max |grad_q w| / sqrt(1 − w) (exact 5.9238), pitch units

// Field of a unit circular current loop (radius a) at cylindrical (rho, z), z > 0. Returns (B_rho, B_z)
// up to the constant mu0 I / pi.
vec2 ferrofluid_loop(float a, float rho, float z) {
    rho = max(rho, 1e-4);
    float s = a * a + rho * rho + z * z;
    float al2 = max(s - 2. * a * rho, 1e-9), be2 = s + 2. * a * rho, be = sqrt(be2);
    float m = clamp(1. - al2 / be2, 0., 1. - 1e-7);
    float A = 1., B = sqrt(1. - m), sum = .5 * m, pw = .5;
    for (int i = 0; i < 4; i++) {
        float c = .5 * (A - B), an = .5 * (A + B);
        B = sqrt(A * B); A = an; pw *= 2.; sum += pw * c * c;
    }
    float K = PI / (2. * A), E = K * (1. - sum);
    float den = 2. * al2 * be;
    return vec2(z * (s * E - al2 * K) / (den * rho), ((a * a - rho * rho - z * z) * E + al2 * K) / den);
}

// Vacuum field of the disc magnet at radius r on the plane `height` above the pool plane.
// Returns (H_rho, H_z), arbitrary common scale.
vec2 ferrofluidField(float r, float height, FerrofluidSpec s) {
    float a = max(s.magnetRadius, 1e-3), T = max(s.magnetThick, 1e-3);
    float zc = max(s.magnetDepth, .01) + height + .5 * T, dz = T / (2. * sqrt(3.));
    return ferrofluid_loop(a, r, zc - dz) + ferrofluid_loop(a, r, zc + dz);
}

// ------------------------------------------------------------------ per-pixel radial table
float ferrofluid_tA[FERROFLUID_N], ferrofluid_tT[FERROFLUID_N], ferrofluid_tB[FERROFLUID_N], ferrofluid_tR[FERROFLUID_N];
float ferrofluid_tHr[FERROFLUID_N], ferrofluid_tHz[FERROFLUID_N];
bool ferrofluid_ready = false;
FerrofluidSpec ferrofluid_key;
// derived: x = Amax, y = |A''|max, z = Gt (max |t'|, |t/r|), w = |bulge''|max
vec4 ferrofluid_bnd;
// derived: x = level drop, y = meniscus height, z = capillary length, w = zcap
vec4 ferrofluid_lev;
// derived: x = |A'|max, y = |bulge'|max + meniscus slope, z = highest surface point (world y), w = mean(P)
vec4 ferrofluid_bnd2;
// derived: x = mean(P) over the cell, y = max |grad_q P| (pitch units)
vec4 ferrofluid_prof;

// Peak profile from the lattice field w: cone coordinate rho = sqrt(1 − w + e²) − e (rounded at the
// tip by e = tipRound), exponential flank exp(−c·rho) (concave), normalised to P(tip) = 1, P(w = 0) = 0.
float ferrofluid_profile(float w, float c, float e) {
    float rho = sqrt(max(1. - w, 0.) + e * e) - e, rm = sqrt(1. + e * e) - e;
    float lo = exp(-c * rm);
    return (exp(-c * rho) - lo) / (1. - lo);
}

// w (0..1, 1 on lattice points) for q in pitch units: three plane waves 120° apart.
float ferrofluid_wave(vec2 q) {
    const float k = 7.2551975;                                         // 4π/√3
    const vec2 e1 = vec2(0., 1.), e2 = vec2(-.8660254, -.5), e3 = vec2(.8660254, -.5);
    return clamp((cos(k * dot(e1, q)) + cos(k * dot(e2, q)) + cos(k * dot(e3, q)) + 1.5) / 4.5, 0., 1.);
}

// Cell mean of the profile (midpoint rule on the periodic cell; 12² samples are exact to < 1e-5).
float ferrofluid_mean(float c, float e) {
    float acc = 0.;
    for (int j = 0; j < 12; j++) for (int i = 0; i < 12; i++) {
        vec2 uv = (vec2(i, j) + .5) / 12.;
        acc += ferrofluid_profile(ferrofluid_wave(vec2(uv.x + .5 * uv.y, .8660254 * uv.y)), c, e);
    }
    return acc / 144.;
}

void ferrofluid_build(FerrofluidSpec s) {
    float Rp = max(s.poolRadius, 1e-3), dr = Rp / float(FERROFLUID_N - 1);
    float hgt = .25 * s.pitch;
    vec2 H0 = ferrofluidField(0., hgt, s);
    float he0 = max(sqrt(H0.y * H0.y + s.tangent * H0.x * H0.x), 1e-12);
    float F = max(s.field, 0.) * max(s.drive, 0.);
    float lam = max(s.pitch, 1e-4), lmax = max(s.leanMax, 1e-4);
    float amax = 0., bmax = 0., gt = 0., ga = 0., gb = 0., ga2 = 0., gb2 = 0., vb = 0.;
    for (int i = 0; i < FERROFLUID_N; i++) {
        float r = float(i) * dr;
        vec2 H = ferrofluidField(r, hgt, s);
        float hm = length(H) + 1e-12;
        float he = sqrt(H.y * H.y + s.tangent * H.x * H.x) / he0;
        float R = F * he;
        float e = max(R * R - 1., 0.);
        e = e * e / (e + max(s.onset, 0.) + 1e-6);
        float sv = sqrt(e + .04) - .2;
        float A = max(s.amp, 0.) * lam * sv / (1. + max(s.ampSat, 0.) * sv);
        A *= smoothstep(.3 * lam, 1.2 * lam, Rp - r);                // no peak fits within ~λ/2 of the wall
        float x = max(s.lean, 0.) * H.x / sqrt(H.y * H.y + .25 * hm * hm);
        float t = x / sqrt(1. + x * x / (lmax * lmax));
        float b = max(s.bulge, 0.) * max(s.field, 0.) * he;
        ferrofluid_tA[i] = A; ferrofluid_tT[i] = t; ferrofluid_tB[i] = b; ferrofluid_tR[i] = R;
        ferrofluid_tHr[i] = H.x / hm; ferrofluid_tHz[i] = H.y / hm;
        amax = max(amax, A); bmax = max(bmax, b);
        if (i > 0) {
            gt = max(gt, max(abs(t - ferrofluid_tT[i - 1]) / dr, abs(t) / r));
            ga = max(ga, abs(A - ferrofluid_tA[i - 1]) / dr);
            gb = max(gb, abs(b - ferrofluid_tB[i - 1]) / dr);
            float r0 = r - dr;
            vb += .5 * (b * r + ferrofluid_tB[i - 1] * r0) * dr;      // ∫ b r dr (trapezoid)
        }
    }
    // second-derivative bounds of the A and bulge profiles (Catmull-Rom curvature ≤ 3 × the knot
    // second difference, verified numerically; used for the local slope margin)
    for (int i = 1; i < FERROFLUID_N - 1; i++) {
        ga2 = max(ga2, abs(ferrofluid_tA[i + 1] - 2. * ferrofluid_tA[i] + ferrofluid_tA[i - 1]));
        gb2 = max(gb2, abs(ferrofluid_tB[i + 1] - 2. * ferrofluid_tB[i] + ferrofluid_tB[i - 1]));
    }
    float lc = lam / TAU;
    float mh = lc * sqrt(2. * (1. - sin(radians(clamp(s.contact, 0., 90.)))));
    float vm = mh * lc * (Rp - lc);                                   // ∫ men r dr ≈ mh lc (Rp − lc)
    float drop = 2. * (vb + vm) / (Rp * Rp);                           // ∫ 2πr / (π Rp²)
    float c = max(s.sharp, .25), e = clamp(s.tipRound, .005, 1.);
    float m = ferrofluid_mean(c, e);
    // max |grad_q P| = max over s = 1 − w of c/N · exp(−c·rho(s)) · |grad w| / (2 sqrt(s + e²)) with
    // |grad w| ≤ G1·sqrt(s) (exact bound, tight near the tip where the maximum sits). 1-D, 256 samples
    // on a quadratic grid, +3 % margin for the sampling.
    float gmax = 0., nrm = c / (1. - exp(-c * (sqrt(1. + e * e) - e)));
    for (int i = 1; i <= 256; i++) {
        float sv = float(i) / 256.; sv *= sv;
        gmax = max(gmax, exp(-c * (sqrt(sv + e * e) - e)) * sqrt(sv) / sqrt(sv + e * e));
    }
    ferrofluid_prof = vec4(m, 1.03 * nrm * .5 * FERROFLUID_G1 * gmax, 0., 0.);
    float zcap = 1.15 * amax + .5 * lam;                                // above every tip (z is measured from the valley floor)
    ferrofluid_bnd = vec4(amax * 1.15, 3. * ga2 / (dr * dr) + 1e-3, gt * 1.5, 3. * gb2 / (dr * dr) + 1e-3);
    ferrofluid_lev = vec4(drop, mh, lc, zcap);
    ferrofluid_bnd2 = vec4(1.5 * ga, 1.5 * gb + mh / max(lc, 1e-5),
                           s.level - drop + 1.15 * bmax + mh + 1.15 * amax * (1. - m) + 1e-4, m);
    ferrofluid_key = s;
    ferrofluid_ready = true;
}

void ferrofluid_prepare(FerrofluidSpec s) {
    if (!ferrofluid_ready || s != ferrofluid_key) ferrofluid_build(s);
}

// Highest point the fluid surface can reach for this spec (world y): a conservative bounding plane.
float ferrofluidTop(FerrofluidSpec s) {
    ferrofluid_prepare(s);
    return ferrofluid_bnd2.z;
}

// Catmull-Rom (C1) lookup of a table at radius r.
float ferrofluid_cr(float y0, float y1, float y2, float y3, float f) {
    return y1 + .5 * f * (y2 - y0 + f * (2. * y0 - 5. * y1 + 4. * y2 - y3 + f * (3. * (y1 - y2) + y3 - y0)));
}
#define FERROFLUID_LOOKUP(T, i0, i1, i2, i3, f) ferrofluid_cr(T[i0], T[i1], T[i2], T[i3], f)
// d/df of the Catmull-Rom segment
float ferrofluid_dcr(float y0, float y1, float y2, float y3, float f) {
    return .5 * (y2 - y0) + f * (2. * y0 - 5. * y1 + 4. * y2 - y3) + 1.5 * f * f * (3. * (y1 - y2) + y3 - y0);
}
#define FERROFLUID_DLOOKUP(T, i0, i1, i2, i3, f) ferrofluid_dcr(T[i0], T[i1], T[i2], T[i3], f)

// Full evaluation. p world; returns the result and writes the conservative distance.
float ferrofluidDist(vec3 p, FerrofluidSpec s, out FerroPeaks o) {
    ferrofluid_prepare(s);
    float Rp = max(s.poolRadius, 1e-3), dr = Rp / float(FERROFLUID_N - 1);
    float lam = max(s.pitch, 1e-4);
    float r = length(p.xz);
    // radial table
    float x = clamp(r / dr, 0., float(FERROFLUID_N - 1) - 1e-3);
    int i1 = int(floor(x)); float f = x - float(i1);
    int i0 = max(i1 - 1, 0), i2 = min(i1 + 1, FERROFLUID_N - 1), i3 = min(i1 + 2, FERROFLUID_N - 1);
    float A = max(FERROFLUID_LOOKUP(ferrofluid_tA, i0, i1, i2, i3, f), 0.);
    float t = FERROFLUID_LOOKUP(ferrofluid_tT, i0, i1, i2, i3, f);
    float bul = FERROFLUID_LOOKUP(ferrofluid_tB, i0, i1, i2, i3, f);
    float R = FERROFLUID_LOOKUP(ferrofluid_tR, i0, i1, i2, i3, f);
    vec2 hd = vec2(FERROFLUID_LOOKUP(ferrofluid_tHr, i0, i1, i2, i3, f), FERROFLUID_LOOKUP(ferrofluid_tHz, i0, i1, i2, i3, f));
    if (r < 1e-4) t = 0.;
    float lc = max(ferrofluid_lev.z, 1e-5), mh = ferrofluid_lev.y, zcap = ferrofluid_lev.w;
    float men = exp(-max(Rp - r, 0.) / lc);
    float base = s.level - ferrofluid_lev.x + bul + mh * men;

    // lean: shear the lattice along the radial field tilt by the height z above the local valley floor
    // (C1 quadratic start over 2·bw, clamped at zcap above every tip), so the foot of a peak stays put
    // and its tip is displaced by t·height: a leaning cone, not a bent one.
    vec2 rh = r > 1e-5 ? p.xz / r : vec2(0.);
    float m = ferrofluid_bnd2.w;
    float u = p.y - (base - A * m), bw = .3 * lam;
    float z = u <= 0. ? 0. : (u < 2. * bw ? u * u / (4. * bw) : u - bw);
    z = min(z, zcap);
    vec2 xs = p.xz - rh * t * z;

    // lattice: crowding, swirl, smooth warp
    float lamE = lam / (1. + max(s.crowd, 0.) * max(s.field * s.drive - 1., 0.));
    float ang = s.swirl * length(xs) / Rp;
    vec2 q = rot2(ang) * xs / lamE;
    vec2 nq = q / max(s.warpScale, 1e-3) + s.seed * vec2(17.1, 31.7);
    q += s.warp * vec2(vnoise(nq) - .5, vnoise(nq + vec2(43.2, 9.7)) - .5) * 2.;
    float wv = ferrofluid_wave(q);
    float c = max(s.sharp, .25), e = clamp(s.tipRound, .005, 1.);
    float P = ferrofluid_profile(wv, c, e);
    float h = base + A * (P - m);
    float fd = p.y - h;

    // Local Lipschitz bound of f = y − h over the ball of radius |fd| (which contains the step): the
    // radial terms are their value at p plus a curvature margin × |fd|, all smooth in p.
    float rho = abs(fd);
    float J = (1. + abs(s.swirl) * (r + rho + zcap * max(s.leanMax, 0.)) / Rp) * (1. + 6. * abs(s.warp) / max(s.warpScale, 1e-3));
    float dA = min(abs(FERROFLUID_DLOOKUP(ferrofluid_tA, i0, i1, i2, i3, f)) / dr + ferrofluid_bnd.y * rho, ferrofluid_bnd2.x);
    float dB = min(abs(FERROFLUID_DLOOKUP(ferrofluid_tB, i0, i1, i2, i3, f)) / dr + ferrofluid_bnd.w * rho
                   + mh / lc * exp(-max(Rp - r - rho, 0.) / lc), ferrofluid_bnd2.y);
    float Ab = min(ferrofluid_bnd.x, A + dA * rho);
    float tb = min(max(s.leanMax, 0.), abs(t) + ferrofluid_bnd.z * rho);
    float jx = 1. + min(z + rho, zcap) * ferrofluid_bnd.z + tb * (dB + dA * m);
    // Pattern slope: max |grad_q P| over the cell (exact 1-D bound, see ferrofluid_build). It is kept
    // independent of w on purpose: the harness accepts hits at |d| < 4e-4·t and takes the normal of map
    // there, so a bound that varies within a peak (∇L large) tilts the normal by d·∇L (rings, halos).
    float Lw = ferrofluid_prof.y * J / lamE;
    float Lx = dB + dA * max(m, 1. - m) + Ab * Lw * jx;
    float Ly = Ab * Lw * tb;
    float d = fd / sqrt(Lx * Lx + (1. + Ly) * (1. + Ly));
    d = max(d, p.y - ferrofluid_bnd2.z);                                 // the whole surface lies below this plane

    // outputs
    vec2 lat = vec2(q.x - q.y / 1.7320508, q.y * 1.1547005);           // triangular basis coords
    vec2 c0 = floor(lat);
    vec2 best = c0; float bd = 1e9;
    for (int j = 0; j < 4; j++) {
        vec2 cl = c0 + vec2(j & 1, j >> 1);
        vec2 dv = vec2(cl.x + .5 * cl.y, cl.y * .8660254) - q;
        float dd = dot(dv, dv);
        if (dd < bd) { bd = dd; best = cl; }
    }
    float ampM = A / max(max(s.amp, 0.) * lam, 1e-6);
    o.h = h;
    o.tip = smoothstep(.45, .9, P) * smoothstep(0., .08, ampM);
    o.field = R / max(s.drive, 1e-6);
    o.id = hash12(best + 7.3 * s.seed);
    o.lattice = lat;
    o.fieldDir = normalize(vec3(rh.x * hd.x, hd.y, rh.y * hd.x) + vec3(0., 1e-6, 0.));
    o.amp = clamp(ampM, 0., 1.);
    o.hc = R;
    o.lean = t;
    o.meniscus = men;
    o.rise = h - s.level;
    return d;
}

FerroPeaks ferrofluidPeaks(vec3 p, FerrofluidSpec s) {
    FerroPeaks o;
    ferrofluidDist(p, s, o);
    return o;
}

// Draft-compatible entry points: surface at horizontal position p (2 fixed-point iterations for the lean).
FerroPeaks ferrofluidPeaks(vec2 p, float pitch, float field, FerrofluidSpec s) {
    s.pitch = pitch; s.field = field;
    FerroPeaks o;
    float y = s.level;
    for (int i = 0; i < 3; i++) { ferrofluidDist(vec3(p.x, y, p.y), s, o); y = o.h; }
    return o;
}
FerroPeaks ferrofluidPeaks(vec2 p, float pitch, float field) {
    return ferrofluidPeaks(p, pitch, field, ferrofluidSpec());
}
