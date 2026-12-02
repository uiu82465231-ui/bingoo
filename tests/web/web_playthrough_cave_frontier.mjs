// Wave 2 Web Real-UI Playthrough: Frontier Curved Pond, Wildlife & Luminous Cavern Cave Loop!
// Uses real keyboard/mouse input (WASD + E + K + reload) on exported Web release,
// verifies cave entry, underground mining, mid-cave save/reload, exit back to surface,
// captures showcase screenshots (curved pond, wildlife, cave interior), and checks 0 errors.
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
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.cave, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 15000 });

  // 1. Capture Curved Pond + Wetland Wildlife in Frontier (1,0) at (58.0, 0, 5.5)
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [58.0, 0.0, 5.5];
    obj.location = 'planet';
    obj.frontier = {
      world_seed: 40291,
      generator_version: 1,
      discovered: ['0,0', '1,0', '2,0'],
      node_deltas: {},
    };
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 55.0, null, { timeout: 180000 });
  await page.waitForTimeout(1000);
  const sPond = await page.evaluate(() => window.__starlit);
  await page.screenshot({ path: `${outDir}/wave2_curved_pond_wildlife.png` });
  check((sPond.frontier_rt?.wildlife_count ?? 0) > 0, 'Frontier curved pond & wildlife active in Web build',
    `wildlife=${sPond.frontier_rt?.wildlife_count}`);

  // 2. Position at Luminous Cavern Mouth (46.0, 0, 0.8), walk up to mouth & press E to enter!
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [46.0, 0.0, 0.8];
    obj.bag = [];
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 44.0 && window.__starlit.pos[0] < 48.0, null, { timeout: 180000 });
  await page.waitForTimeout(700);
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${outDir}/wave2_cave_mouth_surface.png` });

  // Press E to enter Luminous Cavern via real keyboard input!
  await page.keyboard.press('KeyE');
  await page.waitForFunction(() => !!window.__starlit?.cave?.in_cave, null, { timeout: 30000 });
  await page.waitForTimeout(800);
  const sInCave = await page.evaluate(() => window.__starlit);
  check(sInCave.cave.in_cave && sInCave.pos[1] < -35.0,
    'Real KeyE enters Luminous Cavern underground layer', JSON.stringify(sInCave.pos));

  const rmbStep = async (dx, dz) => {
    const s = await page.evaluate(() => window.__starlit);
    const ppm = 720 / (s.camera?.ortho_size ?? 10.8);
    const yaw = ((s.camera?.yaw_deg ?? -18) * Math.PI) / 180;
    const pitch = (Math.abs(s.camera?.pitch_deg ?? -36) * Math.PI) / 180;
    const sx = Math.max(80, Math.min(1200, s.screen[0] + (dx * Math.cos(yaw) - dz * Math.sin(yaw)) * ppm));
    const sy = Math.max(80, Math.min(640, s.screen[1] + (dx * Math.sin(yaw) + dz * Math.cos(yaw)) * Math.sin(pitch) * ppm + 30));
    await page.mouse.click(sx, sy, { button: 'right' });
  };

  // Walk NW inside cave toward cave_vein_violet_a (-4.2, -40, -2.5) using REAL RMB clicks!
  const walkEnd = Date.now() + 30000;
  while (Date.now() < walkEnd) {
    const p = await page.evaluate(() => window.__starlit?.pos ?? [0, 0, 0]);
    if (p[0] <= -2.7 && p[2] <= -1.2) break;
    await rmbStep(Math.max(-3.5, -3.5 - p[0]), Math.max(-3.5, -2.0 - p[2]));
    await page.waitForTimeout(700);
  }
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${outDir}/wave2_cave_interior_creatures.png` });

  // Mine violet vein via real KeyE!
  await page.keyboard.press('KeyE');
  await page.waitForFunction(() => (window.__starlit?.bag || []).some((it) => it.item_id === 'ore_violet' && it.count >= 1), null, { timeout: 20000 }).catch(() => {});
  await page.waitForTimeout(400);
  const sMined = await page.evaluate(() => window.__starlit);
  const hasViolet = (sMined.bag || []).some((it) => it.item_id === 'ore_violet' && it.count >= 1);
  check(hasViolet, 'Real KeyE inside cave mines ore_violet into Bag', JSON.stringify(sMined.bag));

  // Save mid-cave (KeyK) -> browser reload -> verify restored underground!
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => {
    try { return !!JSON.parse(localStorage.getItem(k) || '{}')?.cave?.in_cave; } catch { return false; }
  }, SAVE_KEY, { timeout: 30000 });
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit?.cave?.in_cave, null, { timeout: 180000 });
  await page.waitForTimeout(700);
  const sReload = await page.evaluate(() => window.__starlit);
  check(sReload.cave.in_cave && sReload.pos[1] < -35.0,
    'Browser reload restores Explorer mid-cave on solid underground floor', JSON.stringify(sReload.pos));

  // Walk SE back to Cave Exit Shaft (0, -40, 4.2) via REAL RMB clicks and press E to climb back out!
  await page.mouse.click(640, 360);
  await page.waitForTimeout(350);
  const exitEnd = Date.now() + 30000;
  while (Date.now() < exitEnd) {
    const p = await page.evaluate(() => window.__starlit?.pos ?? [-9, 0, -9]);
    if (Math.hypot(p[0] - 0.0, p[2] - 4.0) <= 1.8) break;
    await rmbStep(Math.max(-3.5, Math.min(3.5, 0.0 - p[0])), Math.max(-3.5, Math.min(3.5, 4.0 - p[2])));
    await page.waitForTimeout(700);
  }
  await page.waitForTimeout(500);
  await page.keyboard.press('KeyE');
  await page.waitForFunction(() => window.__starlit && window.__starlit.cave && !window.__starlit.cave.in_cave, null, { timeout: 30000 });
  await page.waitForTimeout(600);
  const sBack = await page.evaluate(() => window.__starlit);
  check(!sBack.cave.in_cave && sBack.pos[0] > 44.0 && Math.abs(sBack.pos[1]) < 0.3,
    'Real KeyE at Cave Exit climbs cleanly back to Surface Cave Mouth', JSON.stringify(sBack.pos));

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}

console.log(`WEB WAVE 2 CAVE & FRONTIER FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
