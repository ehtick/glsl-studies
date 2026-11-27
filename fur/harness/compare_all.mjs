#!/usr/bin/env node
// Runs full comparative verification across all 10 fur studies:
//   1. glslangValidator -S frag strict compile check on all 10 standalone shaders
//   2. 360-degree 8-angle orbit renders for all 10 studies (fur/review/<id>/orbit360.png)
//   3. Temporal-shimmer micro-orbit check (2-degree azimuth nudge, mean abs diff)
//   4. Combined 10-study comparison sheets:
//      - fur/review/compare_heroes.png      (5x2 hero renders)
//      - fur/review/compare_grayscale.png   (5x2 identical neutral-light grayscale renders)
//      - fur/review/compare_closeups.png    (5x2 close-up renders)
//      - fur/review/compare_lighting.png    (10x2 grazing + backlight renders)
//      - fur/review/compare_extremes.png    (10x4 density low/high + length low/high)
//      - fur/review/compare_orbit_strip.png (10x4 0/90/180/270 deg orbit strip)
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { runJobs } from './render.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');

const STUDIES = [
  { id: '01_zebra_flank',          title: '01 Zebra flank',          hero: [0.35, 0.42, 2.25], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '02_rex_rabbit_flank',     title: '02 Rex rabbit flank',     hero: [0.38, 0.45, 2.20], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '03_merino_sheep_fleece',  title: '03 Merino sheep fleece',  hero: [0.40, 0.48, 2.25], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '04_red_fox_brush',        title: '04 Red fox brush',        hero: [0.22, 0.26, 2.65], target: [0.0, -0.02, 0.0], fov: 34 },
  { id: '05_lion_mane',            title: '05 Lion mane',            hero: [0.32, 0.22, 2.48], target: [0.0, -0.06, 0.0], fov: 36 },
  { id: '06_musk_ox_skirt',        title: '06 Musk ox skirt',        hero: [0.30, 0.14, 2.55], target: [0.0, -0.05, 0.0], fov: 35 },
  { id: '07_wild_boar_shoulder',   title: '07 Wild boar shoulder',   hero: [0.42, 0.42, 2.25], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '08_sea_otter_coat',       title: '08 Sea otter coat',       hero: [0.36, 0.44, 2.22], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '09_polar_bear_coat',      title: '09 Polar bear coat',      hero: [0.38, 0.36, 2.30], target: [0.0, 0.0, 0.0],  fov: 34 },
  { id: '10_porcupine_quills_fur', title: '10 N.A. porcupine',       hero: [0.55, 0.38, 2.35], target: [0.0, 0.02, 0.0], fov: 35 },
];

// 1. Strict GLSL ES 3.00 compile check on all 10 studies
const compileResults = [];
for (const s of STUDIES) {
  const shaderAbs = path.join(REPO_ROOT, 'fur/lib', `${s.id}.glsl`);
  execFileSync('glslangValidator', ['-S', 'frag', shaderAbs], { stdio: 'pipe' });
  const bytes = fs.statSync(shaderAbs).size;
  const lines = fs.readFileSync(shaderAbs, 'utf8').split('\n').length;
  compileResults.push({ id: s.id, ok: true, bytes, lines });
  console.log(`[glslangValidator] PASS  ${s.id}.glsl (${lines} lines, ${(bytes / 1024).toFixed(1)} KB)`);
}

// 2. Queue 8-angle 360-degree orbit + 2-degree micro-nudge temporal stability check for all 10 studies
const jobs = [];
for (const s of STUDIES) {
  const reviewDir = path.join(REPO_ROOT, 'fur/review', s.id);
  const r = Math.hypot(s.hero[0], s.hero[2]);
  const y = s.hero[1];
  const baseA = Math.atan2(s.hero[0], s.hero[2]);
  for (let i = 0; i < 8; i++) {
    const a = baseA + (i / 8) * Math.PI * 2;
    jobs.push({
      shaderUrl: `/fur/lib/${s.id}.glsl`,
      width: 360,
      height: 270,
      camPos: [Math.sin(a) * r, y, Math.cos(a) * r],
      camTarget: s.target,
      camFov: s.fov,
      lightMode: 1,
      colorMode: 0,
      outPath: path.join(reviewDir, `orbit_${i}.png`),
      _meta: { id: s.id, kind: 'orbit', angleIdx: i }
    });
  }
  // Micro-nudge (+2 deg azimuth) for temporal shimmer check against orbit_0
  const aNudge = baseA + (2.0 * Math.PI) / 180.0;
  jobs.push({
    shaderUrl: `/fur/lib/${s.id}.glsl`,
    width: 360,
    height: 270,
    camPos: [Math.sin(aNudge) * r, y, Math.cos(aNudge) * r],
    camTarget: s.target,
    camFov: s.fov,
    lightMode: 1,
    colorMode: 0,
    outPath: path.join(reviewDir, 'orbit_nudge.png'),
    _meta: { id: s.id, kind: 'nudge' }
  });
}

console.log(`Rendering ${jobs.length} orbit & stability frames across 10 studies...`);
const renderResults = await runJobs(jobs.map(({ _meta, ...rest }) => rest));

const timingByStudy = {};
for (let i = 0; i < renderResults.length; i++) {
  const meta = jobs[i]._meta;
  const r = renderResults[i];
  if (!timingByStudy[meta.id]) timingByStudy[meta.id] = { orbitMs: [], minLum: 255, maxLum: 0 };
  if (meta.kind === 'orbit') {
    timingByStudy[meta.id].orbitMs.push(r.drawMs);
    timingByStudy[meta.id].minLum = Math.min(timingByStudy[meta.id].minLum, r.minLum);
    timingByStudy[meta.id].maxLum = Math.max(timingByStudy[meta.id].maxLum, r.maxLum);
  }
}

// 3. Stitch per-study 360-degree orbit sheets, combined comparison sheets, and compute temporal nudge stats
const py = `
from PIL import Image, ImageDraw
import os, sys, json, math

repo = sys.argv[1]
studies = json.loads(sys.argv[2])
rev = os.path.join(repo, 'fur', 'review')

def label_paste(sheet, draw, im, x, y, label):
    sheet.paste(im, (x, y))
    if label:
        tw = len(label) * 6 + 14
        draw.rectangle([x + 6, y + 6, x + 6 + tw, y + 24], fill=(14, 14, 18))
        draw.text((x + 12, y + 9), label, fill=(242, 242, 245))

# Per-study 8-angle orbit360.png + temporal nudge MAD
nudge_stats = {}
for s in studies:
    d = os.path.join(rev, s['id'])
    ims = [Image.open(os.path.join(d, f'orbit_{i}.png')).convert('RGB') for i in range(8)]
    w, h = ims[0].size
    sheet = Image.new('RGB', (4 * w, 2 * h), (18, 18, 22))
    draw = ImageDraw.Draw(sheet)
    for i, im in enumerate(ims):
        r, c = divmod(i, 4)
        label_paste(sheet, draw, im, c * w, r * h, f'{i*45} deg')
    sheet.save(os.path.join(d, 'orbit360.png'))

    # Temporal stability check: mean abs RGB diff between orbit_0 and +2 deg nudge
    im0 = ims[0]
    im1 = Image.open(os.path.join(d, 'orbit_nudge.png')).convert('RGB')
    b0, b1 = im0.tobytes(), im1.tobytes()
    diff_sum = 0
    for a, b in zip(b0, b1):
        diff_sum += abs(a - b)
    mad = diff_sum / len(b0)
    nudge_stats[s['id']] = round(mad, 2)

def make_grid(items, cols, cell_size, out_name):
    cw, ch = cell_size
    rows = math.ceil(len(items) / cols)
    sheet = Image.new('RGB', (cols * cw, rows * ch), (16, 16, 20))
    draw = ImageDraw.Draw(sheet)
    for idx, (path_im, label) in enumerate(items):
        r, c = divmod(idx, cols)
        im = Image.open(path_im).convert('RGB').resize((cw, ch), Image.Resampling.LANCZOS)
        label_paste(sheet, draw, im, c * cw, r * ch, label)
    sheet.save(os.path.join(rev, out_name))

# 1. 5x2 Hero comparison
make_grid([(os.path.join(rev, s['id'], 'hero.png'), s['title']) for s in studies], 5, (384, 288), 'compare_heroes.png')

# 2. 5x2 Neutral-light grayscale comparison (silhouette, flow, clump identity)
make_grid([(os.path.join(rev, s['id'], 'st_gray.png'), s['title']) for s in studies], 5, (384, 288), 'compare_grayscale.png')

# 3. 5x2 Close-up comparison
make_grid([(os.path.join(rev, s['id'], 'qa_closeup.png'), s['title']) for s in studies], 5, (384, 288), 'compare_closeups.png')

# 4. 5x4 Grazing + Backlight comparison (pairs side by side)
light_items = []
for s in studies:
    light_items.append((os.path.join(rev, s['id'], 'qa_grazing.png'), s['title'] + ' (Grazing)'))
    light_items.append((os.path.join(rev, s['id'], 'qa_backlight.png'), s['title'] + ' (Backlight)'))
make_grid(light_items, 4, (320, 240), 'compare_lighting.png')

# 5. 10x4 Orbit strip (0, 90, 180, 270 deg)
orbit_items = []
for s in studies:
    for idx, deg in [(0, '0'), (2, '90'), (4, '180'), (6, '270')]:
        orbit_items.append((os.path.join(rev, s['id'], f'orbit_{idx}.png'), f"{s['title']} {deg}d"))
make_grid(orbit_items, 4, (280, 210), 'compare_orbit_strip.png')

# 6. 10x4 Density & Length extremes summary
ext_items = []
for s in studies:
    ext_items.append((os.path.join(rev, s['id'], 'st_dlow.png'),  s['title'] + ' D0.45'))
    ext_items.append((os.path.join(rev, s['id'], 'st_dhigh.png'), s['title'] + ' D1.75'))
    ext_items.append((os.path.join(rev, s['id'], 'st_llow.png'),  s['title'] + ' L0.45'))
    ext_items.append((os.path.join(rev, s['id'], 'st_lhigh.png'), s['title'] + ' L1.70'))
make_grid(ext_items, 4, (280, 210), 'compare_extremes.png')

print(json.dumps(nudge_stats))
`;

const nudgeJson = execFileSync('python3', ['-c', py, REPO_ROOT, JSON.stringify(STUDIES)], { encoding: 'utf8' }).trim();
const nudgeStats = JSON.parse(nudgeJson);

const summary = STUDIES.map((s, idx) => {
  const t = timingByStudy[s.id];
  const avgMs = t.orbitMs.reduce((a, b) => a + b, 0) / t.orbitMs.length;
  return {
    id: s.id,
    compile: 'PASS',
    lines: compileResults[idx].lines,
    avgOrbitMs: Math.round(avgMs * 10) / 10,
    nudge2degMAD: nudgeStats[s.id],
    lumRange: [t.minLum, t.maxLum]
  };
});

fs.writeFileSync(path.join(REPO_ROOT, 'fur/review/verification_summary.json'), JSON.stringify(summary, null, 2));
console.table(summary);
