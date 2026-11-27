#!/usr/bin/env node
// Compiles and renders one or all fibre relighting studies:
//   node fibres/harness/qa_study.mjs <study_id|all> [hero|qa|relight|all]
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { runJobs } from './render.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');

export const STUDIES = {
  '01_milkweed_seed': {
    title: '01 Milkweed Seed Tuft',
    hero:    [0.0, 0.18, 2.55],
    macro:   [0.0, 0.08, 1.35],
    grazing: [2.35, 0.20, 0.60],
    back:    [0.0, 0.25, -2.55],
    target:  [0.0, 0.12, 0.0],
    fov: 35,
    internal: 0.65,
    altInternal: 1.45
  },
  '02_spider_web_dew': {
    title: '02 Dew on Spider Web',
    hero:    [0.15, 0.10, 2.35],
    macro:   [0.25, 0.12, 1.18],
    grazing: [1.95, 0.22, 1.15],
    back:    [-0.15, 0.12, -2.35],
    target:  [0.0, 0.0, 0.0],
    fov: 36,
    internal: 0.40,
    altInternal: 1.10
  },
  '03_silk_membrane': {
    title: '03 Translucent Silk Veil',
    hero:    [0.25, 0.32, 2.45],
    macro:   [0.12, 0.18, 1.25],
    grazing: [2.25, 0.18, 0.65],
    back:    [-0.25, 0.28, -2.45],
    target:  [0.0, 0.0, 0.0],
    fov: 36,
    internal: 0.85,
    altInternal: 1.50
  },
  '04_torn_paper_edge': {
    title: '04 Torn Paper Edge',
    hero:    [0.10, 0.42, 2.25],
    macro:   [0.05, 0.22, 1.12],
    grazing: [2.05, 0.18, 0.80],
    back:    [-0.10, 0.35, -2.25],
    target:  [0.0, 0.0, 0.0],
    fov: 34,
    internal: 0.50,
    altInternal: 1.35
  },
  '05_glass_fibre_bundle': {
    title: '05 Bent Glass-Fibre Bundle',
    hero:    [0.20, 0.22, 2.45],
    macro:   [0.52, 0.22, 1.22],
    grazing: [2.20, 0.18, 0.80],
    back:    [-0.20, 0.22, -2.45],
    target:  [0.05, 0.0, 0.0],
    fov: 35,
    internal: 1.15,
    altInternal: 1.80
  },
  '06_copper_wire_wool': {
    title: '06 Curled Copper Wire Wool',
    hero:    [0.15, 0.25, 2.30],
    macro:   [0.10, 0.15, 1.18],
    grazing: [2.15, 0.20, 0.65],
    back:    [-0.15, 0.25, -2.30],
    target:  [0.0, 0.0, 0.0],
    fov: 35,
    internal: 0.35,
    altInternal: 1.00
  },
  '07_carbon_fibre_tow': {
    title: '07 Splayed Carbon-Fibre Tow',
    hero:    [0.30, 1.05, 3.45],
    macro:   [0.55, 0.35, 1.25],
    grazing: [2.60, 0.30, 0.90],
    back:    [-0.25, 1.05, -3.45],
    target:  [0.08, 0.0, 0.0],
    fov: 35,
    internal: 0.30,
    altInternal: 0.90
  },
  '08_dry_grass_awns': {
    title: '08 Dry Grass Awns',
    hero:    [0.15, 0.25, 2.55],
    macro:   [0.08, 0.28, 1.30],
    grazing: [2.35, 0.22, 0.70],
    back:    [-0.15, 0.25, -2.55],
    target:  [0.0, 0.10, 0.0],
    fov: 35,
    internal: 0.45,
    altInternal: 1.15
  },
  '09_hemp_rope_end': {
    title: '09 Frayed Hemp Rope End',
    hero:    [0.22, 0.28, 2.40],
    macro:   [0.42, 0.18, 1.22],
    grazing: [2.18, 0.24, 0.78],
    back:    [-0.22, 0.28, -2.40],
    target:  [0.05, 0.0, 0.0],
    fov: 35,
    internal: 0.35,
    altInternal: 1.00
  },
  '10_hyphal_mat': {
    title: '10 Microscopic Hyphal Mat',
    hero:    [0.0, 1.05, 2.45],
    macro:   [0.0, 0.35, 1.10],
    grazing: [2.05, 0.32, 0.65],
    back:    [0.0, 1.05, -2.45],
    target:  [0.0, -0.08, 0.0],
    fov: 36,
    internal: 0.90,
    altInternal: 1.60
  }
};

function validateStudy(id) {
  const shaderRel = `fibres/lib/${id}.glsl`;
  const shaderAbs = path.join(REPO_ROOT, shaderRel);
  if (!fs.existsSync(shaderAbs)) throw new Error(`Missing shader: ${shaderRel}`);
  execFileSync('glslangValidator', ['-S', 'frag', shaderAbs], { stdio: 'inherit' });
  console.log(`[glslangValidator] OK: ${shaderRel}`);
}

function buildJobsForStudy(id, mode) {
  const c = STUDIES[id];
  const reviewDir = path.join(REPO_ROOT, 'fibres/review', id);
  fs.mkdirSync(reviewDir, { recursive: true });
  const base = {
    shaderUrl: `/fibres/lib/${id}.glsl`,
    camTarget: c.target,
    camFov: c.fov,
    exposure: 1.0,
    lightMask: 7,
    seed: 0.0,
    debugMode: 0
  };
  const jobs = [];

  // Hero (960x720) + Preview (480x360 jpg)
  jobs.push({ ...base, width: 960, height: 720, camPos: c.hero, lightPreset: 0, internalLight: c.internal, outPath: path.join(reviewDir, 'hero.png') });
  jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 0, internalLight: c.internal, format: 'image/jpeg', quality: 0.92, outPath: path.join(REPO_ROOT, 'previews/fibres', `${id}.jpg`) });

  if (mode === 'qa' || mode === 'all') {
    // Relighting trio at IDENTICAL camera and exposure (1.0): Front/Key (1), Grazing (2), Backlit (3)
    jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 1, internalLight: 0.0, outPath: path.join(reviewDir, 'relight_front.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 2, internalLight: 0.0, outPath: path.join(reviewDir, 'relight_grazing.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 3, internalLight: c.altInternal, outPath: path.join(reviewDir, 'relight_backlit.png') });

    // Multi-angle & diagnostic QA: Macro, Grazing cam, Opposite cam, Debug Tangent/Normal, Debug ID
    jobs.push({ ...base, width: 480, height: 360, camPos: c.macro, lightPreset: 0, internalLight: c.internal, outPath: path.join(reviewDir, 'macro.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.grazing, lightPreset: 0, internalLight: c.internal, outPath: path.join(reviewDir, 'cam_grazing.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.back, lightPreset: 0, internalLight: c.internal, outPath: path.join(reviewDir, 'cam_back.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 0, internalLight: c.internal, debugMode: 1, outPath: path.join(reviewDir, 'dbg_normal.png') });
    jobs.push({ ...base, width: 480, height: 360, camPos: c.hero, lightPreset: 0, internalLight: c.internal, debugMode: 2, outPath: path.join(reviewDir, 'dbg_id.png') });
  }

  return jobs;
}

function stitchStudySheet(id) {
  const reviewDir = path.join(REPO_ROOT, 'fibres/review', id);
  const py = `
from PIL import Image, ImageDraw
import os
d = ${JSON.stringify(reviewDir)}
tiles = [
  ('relight_front.png',   '1. Front / Key (fixed cam+exp)'),
  ('relight_grazing.png', '2. Grazing / Raking'),
  ('relight_backlit.png', '3. Backlit / Internal'),
  ('macro.png',           '4. Macro Close-up'),
  ('cam_grazing.png',     '5. Orbit Grazing View'),
  ('cam_back.png',        '6. Orbit Opposite View'),
  ('dbg_normal.png',      '7. Debug Tangent/Normal'),
  ('dbg_id.png',          '8. Debug Component/Strand ID'),
]
w, h = 480, 360
cols, rows = 4, 2
sheet = Image.new('RGB', (cols * w, rows * h), (16, 17, 20))
draw = ImageDraw.Draw(sheet)
for idx, (fn, label) in enumerate(tiles):
  p = os.path.join(d, fn)
  if not os.path.exists(p): continue
  im = Image.open(p).resize((w, h))
  x, y = (idx % cols) * w, (idx // cols) * h
  sheet.paste(im, (x, y))
  draw.rectangle([x, y, x + w, y + 22], fill=(12, 13, 16))
  draw.text((x + 8, y + 5), label, fill=(235, 238, 245))
sheet.save(os.path.join(d, 'qa_sheet.png'))
`;
  execFileSync('python3', ['-c', py], { stdio: 'inherit' });
}

function stitchMasterRelightingSheet(ids) {
  const py = `
from PIL import Image, ImageDraw
import os
root = ${JSON.stringify(path.join(REPO_ROOT, 'fibres/review'))}
studies = ${JSON.stringify(ids.map(id => [id, STUDIES[id].title]))}
w, h = 360, 270
hdr = 34
cols = ['Hero', 'Front / Key', 'Grazing / Raking', 'Backlit / Internal']
files = ['hero.png', 'relight_front.png', 'relight_grazing.png', 'relight_backlit.png']
sheet = Image.new('RGB', (len(cols) * w, hdr + len(studies) * h), (14, 15, 18))
draw = ImageDraw.Draw(sheet)
for ci, col in enumerate(cols):
  draw.text((ci * w + 12, 10), col, fill=(240, 244, 250))
for ri, (sid, title) in enumerate(studies):
  y = hdr + ri * h
  for ci, fn in enumerate(files):
    p = os.path.join(root, sid, fn)
    if not os.path.exists(p): continue
    im = Image.open(p).resize((w, h), Image.Resampling.LANCZOS)
    sheet.paste(im, (ci * w, y))
    if ci == 0:
      draw.rectangle([0, y, w, y + 22], fill=(12, 13, 16))
      draw.text((8, y + 5), title, fill=(235, 238, 245))
sheet.save(os.path.join(root, 'relighting_comparison.png'))
`;
  execFileSync('python3', ['-c', py], { stdio: 'inherit' });
}

async function main() {
  const target = process.argv[2];
  const mode = process.argv[3] || 'qa';
  if (!target) {
    console.error('Usage: node fibres/harness/qa_study.mjs <study_id|all> [hero|qa|all]');
    process.exit(1);
  }

  const ids = target === 'all' ? Object.keys(STUDIES) : [target];
  for (const id of ids) {
    if (!STUDIES[id]) throw new Error(`Unknown study: ${id}`);
    validateStudy(id);
  }

  const allJobs = [];
  for (const id of ids) allJobs.push(...buildJobsForStudy(id, mode));

  const results = await runJobs(allJobs);
  for (const r of results) {
    console.log(`  ${path.relative(REPO_ROOT, r.outPath).padEnd(50)} ${String(r.drawMs).padStart(6)}ms  lum[${r.minLum}..${r.maxLum}] mean=${r.meanLum} clip=${r.clippedPct}%`);
  }

  if (mode === 'qa' || mode === 'all') {
    for (const id of ids) stitchStudySheet(id);
    if (ids.length === Object.keys(STUDIES).length) {
      stitchMasterRelightingSheet(ids);
      console.log('Saved fibres/review/relighting_comparison.png');
    }
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) await main();
