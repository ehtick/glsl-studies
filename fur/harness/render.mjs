#!/usr/bin/env node
// Shared headless WebGL2 render harness for fur/lib/*.glsl studies.
// Drives local Chrome (ANGLE Metal) over CDP with zero external npm dependencies.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');
const CHROME_BIN = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

function startStaticServer(root) {
  return new Promise((resolve) => {
    const server = http.createServer((req, res) => {
      const urlPath = decodeURIComponent(req.url.split('?')[0]);
      const fullPath = path.join(root, urlPath === '/' ? 'fur/harness/viewer.html' : urlPath);
      if (!fullPath.startsWith(root) || !fs.existsSync(fullPath)) {
        res.writeHead(404);
        res.end('Not found');
        return;
      }
      const ext = path.extname(fullPath);
      const mime = ext === '.html' ? 'text/html' : ext === '.js' ? 'text/javascript' : 'text/plain';
      res.writeHead(200, { 'Content-Type': mime, 'Cache-Control': 'no-store' });
      fs.createReadStream(fullPath).pipe(res);
    });
    server.listen(0, '127.0.0.1', () => {
      const { port } = server.address();
      resolve({ server, port });
    });
  });
}

async function launchChrome(port) {
  const userDataDir = fs.mkdtempSync('/tmp/glsl-fur-chrome-');
  const debugPort = 9222 + Math.floor(Math.random() * 500);
  const proc = spawn(CHROME_BIN, [
    '--headless=new',
    `--remote-debugging-port=${debugPort}`,
    `--user-data-dir=${userDataDir}`,
    '--no-first-run',
    '--no-default-browser-check',
    '--enable-webgl',
    '--ignore-gpu-blocklist',
    '--use-gl=angle',
    '--use-angle=metal',
    '--disable-gpu-sandbox',
    '--window-size=1280,960',
    `http://127.0.0.1:${port}/fur/harness/viewer.html`
  ], { stdio: ['ignore', 'pipe', 'pipe'] });

  let wsUrl = null;
  for (let i = 0; i < 60; i++) {
    await new Promise((r) => setTimeout(r, 150));
    try {
      const resp = await fetch(`http://127.0.0.1:${debugPort}/json/list`);
      const list = await resp.json();
      const page = list.find((t) => t.type === 'page' && t.webSocketDebuggerUrl);
      if (page) { wsUrl = page.webSocketDebuggerUrl; break; }
    } catch {}
  }
  if (!wsUrl) {
    proc.kill('SIGKILL');
    throw new Error('Failed to connect to headless Chrome CDP');
  }
  return { proc, wsUrl, userDataDir };
}

class CDP {
  constructor(wsUrl) {
    this.ws = new WebSocket(wsUrl);
    this.id = 0;
    this.pending = new Map();
    this.ready = new Promise((resolve, reject) => {
      this.ws.addEventListener('open', resolve);
      this.ws.addEventListener('error', reject);
    });
    this.ws.addEventListener('message', (ev) => {
      const msg = JSON.parse(ev.data);
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) reject(new Error(msg.error.message));
        else resolve(msg.result);
      }
    });
  }
  async send(method, params = {}) {
    await this.ready;
    const id = ++this.id;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }
  async evalAsync(expression) {
    const res = await this.send('Runtime.evaluate', {
      expression,
      awaitPromise: true,
      returnByValue: true
    });
    if (res.exceptionDetails) {
      throw new Error(res.exceptionDetails.exception?.description || res.exceptionDetails.text || 'Eval failed');
    }
    return res.result?.value;
  }
  close() { this.ws.close(); }
}

export async function runJobs(jobs) {
  const { server, port } = await startStaticServer(REPO_ROOT);
  const { proc, wsUrl, userDataDir } = await launchChrome(port);
  const cdp = new CDP(wsUrl);
  try {
    for (let i = 0; i < 40; i++) {
      const ok = await cdp.evalAsync('Boolean(window.__HARNESS_READY__)');
      if (ok) break;
      await new Promise((r) => setTimeout(r, 100));
    }
    const results = [];
    for (const job of jobs) {
      const outPath = job.outPath;
      const payload = { ...job };
      delete payload.outPath;
      const res = await cdp.evalAsync(`window.__renderJob(${JSON.stringify(payload)})`);
      const b64 = res.dataUrl.split(',')[1];
      fs.mkdirSync(path.dirname(outPath), { recursive: true });
      fs.writeFileSync(outPath, Buffer.from(b64, 'base64'));
      results.push({
        outPath,
        drawMs: res.drawMs,
        meanLum: res.meanLum,
        minLum: res.minLum,
        maxLum: res.maxLum
      });
    }
    return results;
  } finally {
    proc.kill('SIGKILL');
    server.close();
    await new Promise((r) => setTimeout(r, 80));
    try { fs.rmSync(userDataDir, { recursive: true, force: true }); } catch {}
  }
}

// CLI entry: node fur/harness/render.mjs <jobs.json>
if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const specPath = process.argv[2];
  if (!specPath) {
    console.error('Usage: node fur/harness/render.mjs <jobs.json>');
    process.exit(2);
  }
  const jobs = JSON.parse(fs.readFileSync(specPath, 'utf8'));
  const results = await runJobs(jobs);
  for (const r of results) {
    console.log(`${path.relative(REPO_ROOT, r.outPath)}  ${r.drawMs}ms  lum[${r.minLum}..${r.maxLum}] mean=${r.meanLum}`);
  }
}
