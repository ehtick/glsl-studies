#!/usr/bin/env node
// Temporal stability + numeric sanity check for fibre studies.
//   node fibres/harness/orbit_check.mjs [study_id ...]
// Renders a 24-frame orbit (1.5 deg steps) per study at 480x360, then reports
//   - flicker: mean |frame_i - avg(frame_i-1, frame_i+1)| over fibre pixels (0..255).
//     A stable fibre moves smoothly, so the second difference stays small; shimmering
//     sub-pixel fibres pop in and out and raise it.
//   - nan: count of pure-magenta/black-hole pixels is not measurable from 8-bit output,
//     so non-finite values are caught by rendering with exposure 1 and checking for
//     exact (0,0,0) pixels inside the subject bounding box.
// Writes fibres/review/<id>/orbit_strip.png (every 4th frame) for visual review.
import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { runJobs } from './render.mjs';
import { STUDIES } from './qa_study.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');
const ids = process.argv.slice(2).length ? process.argv.slice(2) : Object.keys(STUDIES);

const jobs = [];
for (const id of ids) {
  const c = STUDIES[id];
  const dir = path.join('/tmp/fibre_orbit', id);
  fs.mkdirSync(dir, { recursive: true });
  const off = c.hero.map((v, i) => v - c.target[i]);
  const r = Math.hypot(off[0], off[2]);
  const a0 = Math.atan2(off[0], off[2]);
  for (let f = 0; f < 24; f++) {
    const a = a0 + f * (1.5 * Math.PI / 180);
    jobs.push({
      shaderUrl: `/fibres/lib/${id}.glsl`, width: 480, height: 360,
      camPos: [c.target[0] + Math.sin(a) * r, c.hero[1], c.target[2] + Math.cos(a) * r],
      camTarget: c.target, camFov: c.fov, lightPreset: 0, internalLight: c.internal,
      exposure: 1.0, lightMask: 7, seed: 0, debugMode: 0,
      outPath: path.join(dir, `f${String(f).padStart(2, '0')}.png`)
    });
  }
}
await runJobs(jobs);

const py = `
import json, os, sys
from PIL import Image
import numpy as np
root = '/tmp/fibre_orbit'
ids = ${JSON.stringify(ids)}
out = {}
for sid in ids:
    fr = [np.asarray(Image.open(os.path.join(root, sid, 'f%02d.png' % i)).convert('RGB')).astype(np.float32) for i in range(24)]
    bg = fr[0][2:12, 2:12].reshape(-1, 3).mean(0)
    sec = []
    for i in range(1, 23):
        mask = (np.abs(fr[i] - bg).sum(2) > 24)
        if mask.sum() == 0: continue
        d = np.abs(fr[i] - 0.5 * (fr[i - 1] + fr[i + 1])).sum(2)
        sec.append(float(d[mask].mean() / 3.0))
    zeros = int(sum(((f.sum(2) == 0)).sum() for f in fr))
    out[sid] = {'flicker2nd': round(float(np.mean(sec)), 2), 'flickerMax': round(float(np.max(sec)), 2), 'pureBlackPx': zeros}
    strip = Image.new('RGB', (6 * 240, 180))
    for k, i in enumerate(range(0, 24, 4)):
        strip.paste(Image.fromarray(fr[i].astype(np.uint8)).resize((240, 180)), (k * 240, 0))
    strip.save(os.path.join('${path.join(REPO_ROOT, 'fibres/review')}', sid, 'orbit_strip.png'))
print(json.dumps(out, indent=1))
`;
const res = execFileSync('python3', ['-c', py]).toString();
console.log(res);
fs.writeFileSync(path.join(REPO_ROOT, 'fibres/review/orbit_stability.json'), res);
