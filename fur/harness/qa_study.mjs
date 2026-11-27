#!/usr/bin/env node
// Compiles and renders a single fur study: hero, preview jpg, 6-view QA sheet, and mode/stress sheet.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { runJobs } from './render.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');

const id = process.argv[2];
const mode = process.argv[3] || 'full'; // 'hero' | 'qa' | 'full' | 'orbit'
if (!id) {
  console.error('Usage: node fur/harness/qa_study.mjs <study_id> [hero|qa|full|orbit]');
  process.exit(2);
}

const shaderRel = `fur/lib/${id}.glsl`;
const shaderAbs = path.join(REPO_ROOT, shaderRel);
if (!fs.existsSync(shaderAbs)) {
  console.error(`Shader not found: ${shaderRel}`);
  process.exit(1);
}

// 1. Strict GLSL ES 3.00 compile check
execFileSync('glslangValidator', ['-S', 'frag', shaderAbs], { stdio: 'inherit' });
console.log(`[glslangValidator] OK: ${shaderRel}`);

// Per-study camera framing (hero, front, side, back, closeup)
const CAMERAS = {
  '01_zebra_flank': {
    hero: [0.42, 0.48, 2.55], target: [0.0, 0.02, 0.0], fov: 34,
    front: [0.0, 0.14, 2.58], side: [2.45, 0.22, 0.45], back: [0.0, 0.18, -2.58],
    closeup: [0.18, 0.16, 1.38], modeAlt: { colorMode: 2, label: 'Uniform Coat' }
  },
  '02_rex_rabbit_flank': {
    hero: [0.42, 0.48, 2.55], target: [0.0, 0.0, 0.0], fov: 34,
    front: [0.0, 0.16, 2.55], side: [2.45, 0.22, 0.42], back: [0.0, 0.20, -2.55],
    closeup: [0.16, 0.22, 1.38], modeAlt: { colorMode: 2, label: 'Raking Highlight' }
  },
  '03_merino_sheep_fleece': {
    hero: [0.40, 0.48, 2.25], target: [0.0, 0.0, 0.0], fov: 34,
    front: [0.0, 0.18, 2.25], side: [2.18, 0.22, 0.45], back: [0.0, 0.20, -2.25],
    closeup: [0.18, 0.24, 1.30], modeAlt: { modeParam: 0.75, label: 'Parted Staples' }
  },
  '04_red_fox_brush': {
    hero: [0.22, 0.26, 2.65], target: [0.0, -0.02, 0.0], fov: 34,
    front: [0.0, 0.10, 2.65], side: [2.45, 0.18, 0.60], back: [0.0, 0.15, -2.65],
    closeup: [0.35, 0.12, 1.48], modeAlt: { colorMode: 1, label: 'Neutral Grayscale' }
  },
  '05_lion_mane': {
    hero: [0.32, 0.22, 2.48], target: [0.0, -0.06, 0.0], fov: 36,
    front: [0.0, 0.12, 2.50], side: [2.35, 0.18, 0.45], back: [0.0, 0.16, -2.50],
    closeup: [0.28, 0.10, 1.42], modeAlt: { modeParam: 0.7, label: 'Darker Mane' }
  },
  '06_musk_ox_skirt': {
    hero: [0.30, 0.14, 2.55], target: [0.0, -0.05, 0.0], fov: 35,
    front: [0.0, 0.10, 2.55], side: [2.38, 0.12, 0.42], back: [0.0, 0.12, -2.55],
    closeup: [0.22, -0.22, 1.45], modeAlt: { bgColor: [0.03, 0.035, 0.04], label: 'Dark Backdrop' }
  },
  '07_wild_boar_shoulder': {
    hero: [0.42, 0.42, 2.25], target: [0.0, 0.0, 0.0], fov: 34,
    front: [0.0, 0.18, 2.25], side: [2.15, 0.25, 0.45], back: [0.0, 0.20, -2.25],
    closeup: [0.20, 0.24, 1.26], modeAlt: { colorMode: 2, label: 'Skin/Bristle ID' }
  },
  '08_sea_otter_coat': {
    hero: [0.36, 0.44, 2.22], target: [0.0, 0.0, 0.0], fov: 34,
    front: [0.0, 0.18, 2.24], side: [2.15, 0.22, 0.42], back: [0.0, 0.20, -2.24],
    closeup: [0.16, 0.20, 1.28], modeAlt: { modeParam: 1.0, label: 'Wetted & Parted' }
  },
  '09_polar_bear_coat': {
    hero: [0.38, 0.36, 2.30], target: [0.0, 0.0, 0.0], fov: 34,
    front: [0.0, 0.16, 2.30], side: [2.20, 0.22, 0.45], back: [0.0, 0.18, -2.30],
    closeup: [0.20, 0.22, 1.32], modeAlt: { lightMode: 3, bgColor: [0.06, 0.08, 0.11], label: 'Backlit Silhouette' }
  },
  '10_porcupine_quills_fur': {
    hero: [0.62, 0.44, 2.55], target: [0.0, 0.0, 0.0], fov: 35,
    front: [0.0, 0.22, 2.60], side: [2.50, 0.24, 0.40], back: [-0.30, 0.24, -2.55],
    closeup: [0.35, 0.20, 1.38], modeAlt: { colorMode: 2, label: 'Quill/Fur ID' }
  }
};

const cam = CAMERAS[id] || CAMERAS['01_zebra_flank'];
const reviewDir = path.join(REPO_ROOT, 'fur/review', id);
fs.mkdirSync(reviewDir, { recursive: true });

const base = {
  shaderUrl: `/${shaderRel}`,
  camTarget: cam.target,
  camFov: cam.fov
};

const jobs = [];
// Hero (960x720) + Preview (480x360 jpg)
jobs.push({ ...base, width: 960, height: 720, camPos: cam.hero, lightMode: 0, colorMode: 0, outPath: path.join(reviewDir, 'hero.png') });
jobs.push({ ...base, width: 480, height: 360, camPos: cam.hero, lightMode: 0, colorMode: 0, format: 'image/jpeg', quality: 0.92, outPath: path.join(REPO_ROOT, 'previews/fur', `${id}.jpg`) });

if (mode === 'qa' || mode === 'full') {
  const W = 480, H = 360;
  jobs.push({ ...base, width: W, height: H, camPos: cam.front, lightMode: 0, outPath: path.join(reviewDir, 'qa_front.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.side, lightMode: 0, outPath: path.join(reviewDir, 'qa_side.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.back, lightMode: 0, outPath: path.join(reviewDir, 'qa_back.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 2, outPath: path.join(reviewDir, 'qa_grazing.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 3, outPath: path.join(reviewDir, 'qa_backlight.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.closeup, lightMode: 0, outPath: path.join(reviewDir, 'qa_closeup.png') });
}

if (mode === 'full') {
  const W = 480, H = 360;
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 1, colorMode: 1, outPath: path.join(reviewDir, 'st_gray.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 0, ...(cam.modeAlt || {}), outPath: path.join(reviewDir, 'st_alt.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 0, density: 0.45, outPath: path.join(reviewDir, 'st_dlow.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 0, density: 1.75, outPath: path.join(reviewDir, 'st_dhigh.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 0, length: 0.45, outPath: path.join(reviewDir, 'st_llow.png') });
  jobs.push({ ...base, width: W, height: H, camPos: cam.hero, lightMode: 0, length: 1.70, outPath: path.join(reviewDir, 'st_lhigh.png') });
}

if (mode === 'orbit') {
  const W = 400, H = 300;
  const r = Math.hypot(cam.hero[0], cam.hero[2]);
  const y = cam.hero[1];
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2;
    jobs.push({
      ...base, width: W, height: H,
      camPos: [Math.sin(a) * r, y, Math.cos(a) * r],
      lightMode: 1, colorMode: 0,
      outPath: path.join(reviewDir, `orbit_${i}.png`)
    });
  }
}

const results = await runJobs(jobs);
for (const r of results) {
  console.log(`  ${path.relative(REPO_ROOT, r.outPath)}  ${r.drawMs}ms  lum[${r.minLum}..${r.maxLum}] mean=${r.meanLum}`);
}

// Stitch contact sheets using Python PIL
if (mode === 'qa' || mode === 'full' || mode === 'orbit') {
  const py = `
from PIL import Image, ImageDraw
import os, sys

d = sys.argv[1]
mode = sys.argv[2]
alt_label = sys.argv[3]

def stitch(items, cols, out_path):
    imgs = [(label, Image.open(os.path.join(d, fname))) for label, fname in items]
    w, h = imgs[0][1].size
    rows = (len(imgs) + cols - 1) // cols
    sheet = Image.new('RGB', (cols * w, rows * h), (20, 20, 22))
    draw = ImageDraw.Draw(sheet)
    for idx, (label, im) in enumerate(imgs):
        r, c = divmod(idx, cols)
        sheet.paste(im, (c * w, r * h))
        draw.rectangle([c * w + 6, r * h + 6, c * w + 6 + len(label) * 7 + 12, r * h + 26], fill=(15, 15, 18))
        draw.text((c * w + 12, r * h + 10), label, fill=(240, 240, 240))
    sheet.save(out_path)

if mode in ('qa', 'full'):
    stitch([
        ('Front', 'qa_front.png'),
        ('Side', 'qa_side.png'),
        ('Back', 'qa_back.png'),
        ('Grazing Light', 'qa_grazing.png'),
        ('Backlight', 'qa_backlight.png'),
        ('Close-up', 'qa_closeup.png'),
    ], 3, os.path.join(d, 'qa6.png'))

if mode == 'full':
    stitch([
        ('Neutral Grayscale', 'st_gray.png'),
        (alt_label, 'st_alt.png'),
        ('Density 0.45x', 'st_dlow.png'),
        ('Density 1.75x', 'st_dhigh.png'),
        ('Length 0.45x', 'st_llow.png'),
        ('Length 1.70x', 'st_lhigh.png'),
    ], 3, os.path.join(d, 'stress.png'))

if mode == 'orbit':
    stitch([(f'{i*45} deg', f'orbit_{i}.png') for i in range(8)], 4, os.path.join(d, 'orbit360.png'))
`;
  execFileSync('python3', ['-c', py, reviewDir, mode, cam.modeAlt?.label || 'Alt Mode'], { stdio: 'inherit' });
}
