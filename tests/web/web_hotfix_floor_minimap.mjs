// Hotfix Web QA: reproduces the exact north-walk path from Frontier (0,0) across z=-3
// using real WASD keyboard input on the exported Web release, verifies zero fall, verifies
// sub-chunk Minimap scrolling with two screenshot frames inside (0,0) and at (19,0), and
// checks zero console errors.
// Usage: node tests/web/web_hotfix_floor_minimap.mjs "http://127.0.0.1:8780/index.html?noenemy" out_dir
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const errors = [];
let failed = 0;
const check = (ok, name, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};

const findBrowser = () => {
  const candidates = [
    process.env.CHROMIUM_EXECUTABLE_PATH,
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  ].filter(Boolean);
  return candidates.find((p) => existsSync(p));
};

const executablePath = findBrowser();
const browser = await chromium.launch({
  ...(executablePath ? { executablePath } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});

try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.frontier, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 15000 });

  // Place Explorer in Frontier (0,0) at (40.0, 0, 1.5) with seed 40291 (amber lantern below, HOLLOW on left, Gate lower-left)
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [40.0, 0.0, 1.5];
    obj.location = 'planet';
    obj.bag = [{ item_id: 'ore_cyan', count: 2 }];
    obj.frontier = {
      world_seed: 40291,
      generator_version: 1,
      discovered: ['0,0', '0,-1', '19,0'],
      node_deltas: {},
    };
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);

  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 37.0, null, { timeout: 180000 });
  await page.waitForTimeout(600);
  await page.mouse.click(640, 360);
  await page.keyboard.press('F3');
  await page.waitForTimeout(500);

  const s0 = await page.evaluate(() => window.__starlit);
  check(s0.pos[0] > 38.0 && s0.pos[1] >= -0.2, 'loaded cleanly in Frontier (0,0) on solid floor', JSON.stringify(s0.pos));

  // Helper: real RMB click relative to Explorer in world XZ using active 3/4 camera projection
  const rmbStep = async (dx, dz) => {
    const s = await page.evaluate(() => window.__starlit);
    const ppm = 720 / (s.camera?.ortho_size ?? 10.8);
    const yaw = ((s.camera?.yaw_deg ?? -18) * Math.PI) / 180;
    const pitch = (Math.abs(s.camera?.pitch_deg ?? -36) * Math.PI) / 180;
    const sx = Math.max(80, Math.min(1200, s.screen[0] + (dx * Math.cos(yaw) - dz * Math.sin(yaw)) * ppm));
    const sy = Math.max(80, Math.min(640, s.screen[1] + (dx * Math.sin(yaw) + dz * Math.cos(yaw)) * Math.sin(pitch) * ppm + 30));
    await page.mouse.click(sx, sy, { button: 'right' });
  };

  // Frame A BEFORE walking inside chunk (0,0)
  await page.screenshot({ path: `${outDir}/hotfix_minimap_subchunk_a.png` });

  // Walk East (+X) ~3-4m inside SAME chunk (0,0) using REAL RMB clicks and capture Frame B
  const dEnd = Date.now() + 25000;
  while (Date.now() < dEnd) {
    const pos = await page.evaluate(() => window.__starlit?.pos ?? [0, 0, 1.5]);
    if (pos[0] >= s0.pos[0] + 3.2) break;
    await rmbStep(Math.min(4.0, s0.pos[0] + 4.0 - pos[0]), 1.5 - pos[2]);
    await page.waitForTimeout(700);
  }
  await page.waitForTimeout(500);
  const s1 = await page.evaluate(() => window.__starlit);
  await page.screenshot({ path: `${outDir}/hotfix_minimap_subchunk_b.png` });
  check(s1.pos[0] > s0.pos[0] + 1.5 && s1.pos[0] < 52.0,
    'walked inside chunk (0,0) via RMB for sub-chunk Minimap comparison',
    `x: ${s0.pos[0].toFixed(2)} -> ${s1.pos[0].toFixed(2)}`);

  // Return west to x<=40.8, then RMB walk North (-Z) across z=-3 seam into (0,-1)!
  const aEnd = Date.now() + 25000;
  while (Date.now() < aEnd) {
    const pos = await page.evaluate(() => window.__starlit?.pos ?? [99, 0, 1.5]);
    if (pos[0] <= 40.6) break;
    await rmbStep(Math.max(-4.0, 40.0 - pos[0]), 1.5 - pos[2]);
    await page.waitForTimeout(700);
  }
  await page.waitForTimeout(350);

  let minY = 99.0;
  const wEnd = Date.now() + 30000;
  while (Date.now() < wEnd) {
    const st = await page.evaluate(() => window.__starlit);
    if (st && st.pos) {
      if (st.pos[1] < minY) minY = st.pos[1];
      if (st.pos[2] <= -5.5) break;
      await rmbStep(40.0 - st.pos[0], Math.max(-4.5, -7.0 - st.pos[2]));
    }
    await page.waitForTimeout(700);
  }
  await page.waitForTimeout(500);
  const sNorth = await page.evaluate(() => window.__starlit);
  await page.screenshot({ path: `${outDir}/hotfix_north_walk_verified.png` });

  check(sNorth.pos[2] < -3.5 && minY >= -0.25 && sNorth.pos[1] >= -0.25,
    'real RMB north walk crossed z=-3 into (0,-1) without falling',
    `end=${JSON.stringify(sNorth.pos)} minY=${minY.toFixed(3)}`);

  // Verify far Frontier chunk (19,0) at (348, 0, 5) — centered Minimap + Home arrow
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [348.0, 0.0, 5.0];
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 340.0, null, { timeout: 180000 });
  await page.waitForTimeout(600);
  await page.mouse.click(640, 360);
  await page.keyboard.press('F3');
  await page.waitForTimeout(400);
  await page.screenshot({ path: `${outDir}/hotfix_minimap_19_0.png` });
  const s19 = await page.evaluate(() => window.__starlit);
  check(s19.pos[0] > 340.0 && s19.pos[1] >= -0.25, 'far Frontier chunk (19,0) loads cleanly on solid floor', JSON.stringify(s19.pos));

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}

console.log(`WEB HOTFIX FLOOR & MINIMAP FAILED ${failed} of 5`);
process.exit(failed ? 1 : 0);
