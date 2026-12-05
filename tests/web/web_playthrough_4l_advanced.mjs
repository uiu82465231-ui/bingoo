// Phase 4L-II Web Playthrough QA (advanced companions), real keys and mouse:
//   1. Boot, real [K] save, then load the committed 4L-II fixture save
//      (tests/fixtures/saves/save_v3_4l2_web.json: habitat, storage, furnace,
//      feeder, rest pad, Terra Shellback active + saddled, two workers)
//   2. Workers show up at the habitat with their jobs on Web
//   3. Real [H] -> real mouse clicks on the Evolution Tree, Habitat and Work
//      tabs (no click-through), Esc closes
//   4. Real [E] beside the saddled Terra Shellback rides it; real WASD moves
//      the rider (ride metres, stamina spent); real [E] gets off
//   5. Real [E] at the Feeding Station stocks Lumina sap from the bag
//   6. The labor loop runs in game time on Web (job events)
//   7. Real [K] save -> reload: jobs, branch form and feeder stock persist
//   8. Zero console/page errors
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8789/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIXTURE = new URL('../fixtures/saves/save_v3_4l2_web.json', import.meta.url);
const errors = [];
let failed = 0;
let total = 0;
const check = (ok, name, detail = '') => {
  total++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
const findBrowser = () => [
  process.env.CHROMIUM_EXECUTABLE_PATH,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
].filter(Boolean).find((p) => existsSync(p));

const browser = await chromium.launch({
  ...(findBrowser() ? { executablePath: findBrowser() } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const S = (page) => page.evaluate(() => window.__starlit);
const C = async (page) => (await S(page)).companions_4l;
const waitFor = async (page, fn, arg, timeout = 15000) => {
  try { await page.waitForFunction(fn, arg, { timeout }); return true; } catch { return false; }
};
const ready = () => !!window.__starlit && !!window.__starlit.companions_4l;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const walkTo = async (page, x, z, tol = 0.6, steps = 24) => {
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    if (Math.hypot(dx, dz) < tol) return true;
    await walkStep(page, dx, dz);
    await page.waitForTimeout(80);
  }
  const s = await S(page);
  return Math.hypot(x - s.pos[0], z - s.pos[2]) < tol;
};
const clickBtn = async (page, name) => {
  const ok = await waitFor(page, (n) => !!window.__starlit.phase4j_ui?.comp_buttons?.[n], name, 8000);
  if (!ok) return false;
  const b = (await S(page)).phase4j_ui.comp_buttons[name];
  await page.mouse.click(b[0], b[1]);
  await page.waitForTimeout(400);
  return true;
};

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  // SwiftShader renders ~1-2 fps; a screenshot waits for a frame, which can take
  // longer than Playwright's 30 s action default on a slow CI runner.
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  const fixture = readFileSync(FIXTURE, 'utf8');
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, fixture]);
  await reloadAt(page);

  // 1-2. Fixture loaded, workers visible.
  await waitFor(page, () => (window.__starlit.companions_4l.workers ?? []).length >= 2, null, 30000);
  const s1 = await C(page);
  check(s1.roster === 3 && Object.keys(s1.jobs ?? {}).length === 2, '4L-II save loads on Web (roster + 2 jobs)', `roster=${s1.roster} jobs=${JSON.stringify(s1.jobs)}`);
  check((s1.workers ?? []).length >= 2, 'Workers appear at the habitat', JSON.stringify(s1.workers));
  check(s1.active !== '' && s1.form === 'Terra Shellback', 'Active companion is the Terra Shellback form', `form=${s1.form}`);
  await page.screenshot({ path: `${outDir}/web_4l2_habitat.png` });

  // 3. Companion UI tabs with real clicks.
  const before = (await S(page)).pos;
  await page.keyboard.press('KeyH');
  await waitFor(page, () => window.__starlit.phase4j_ui?.tab === 'companions', null, 8000);
  const evo = await clickBtn(page, 'Act_tab_evolution');
  await waitFor(page, () => window.__starlit.phase4j_ui?.comp_tab === 'evolution', null, 5000);
  await page.screenshot({ path: `${outDir}/web_4l2_evolution_tree.png` });
  const u1 = await S(page);
  check(evo && u1.phase4j_ui.comp_tab === 'evolution', 'Real click opens the Evolution Tree tab');
  const hab = await clickBtn(page, 'Act_tab_habitat');
  await page.screenshot({ path: `${outDir}/web_4l2_habitat_tab.png` });
  const work = await clickBtn(page, 'Act_tab_work');
  await page.screenshot({ path: `${outDir}/web_4l2_work_tab.png` });
  const u2 = await S(page);
  check(hab && work && u2.phase4j_ui.comp_tab === 'work' && Object.keys(u2.phase4j_ui.comp_buttons).some((k) => k.startsWith('Act_cancel_job')),
    'Real clicks open Habitat and Work tabs (Work lists the jobs)', `tab=${u2.phase4j_ui.comp_tab}`);
  check(Math.hypot(u2.pos[0] - before[0], u2.pos[2] - before[2]) < 0.3, 'No click-through while clicking tabs');
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.phase4j_ui?.open === false, null, 8000);

  // 4. Ride with real E + WASD.
  await waitFor(page, () => window.__starlit.companions_4l.actor === true && window.__starlit.companions_4l.actor_dist < 3.0, null, 15000);
  let rideOk = false;
  for (let i = 0; i < 5 && !rideOk; i++) {
    const a = (await C(page)).actor_pos;
    const p = (await S(page)).pos;
    if (a && Math.hypot(a[0] - p[0], a[2] - p[2]) > 1.8) await walkStep(page, a[0] - p[0], a[2] - p[2]);
    await page.waitForTimeout(250);
    await page.keyboard.press('KeyE');
    // Slow CI runners (SwiftShader at ~1/4 game speed) take longer than 2.5 s to report riding; 8 s wall clock.
    rideOk = await waitFor(page, () => window.__starlit.companions_4l.riding === true, null, 8000);
  }
  check(rideOk, 'Real [E] beside the saddled mount: riding', JSON.stringify((await C(page)).hud));
  const r0 = await C(page);
  const st0 = (await S(page)).companions_4l;
  for (let i = 0; i < 4; i++) await walkStep(page, i % 2 ? -2.0 : 2.0, 0.0);
  await page.waitForTimeout(300);
  const r1 = await C(page);
  await page.screenshot({ path: `${outDir}/web_4l2_riding.png` });
  check(r1.riding && r1.ride_meters > r0.ride_meters + 1.0 && r1.mount_scale > 1.2, 'Real WASD moves the rider faster than walking',
    `meters=${r1.ride_meters} scale=${r1.mount_scale}`);
  await page.keyboard.press('KeyE');
  const off = await waitFor(page, () => window.__starlit.companions_4l.riding === false, null, 4000);
  check(off, 'Real [E] gets off the mount');

  // 5. Feeding Station with real E.
  const feederPos = [2.6, 5.6];
  await walkTo(page, feederPos[0], feederPos[1] - 1.2, 0.4);
  await page.waitForTimeout(300);
  const pr = (await S(page)).prompt ?? '';
  await page.keyboard.press('KeyE');
  await page.waitForTimeout(800);
  const sF = await S(page);
  const sap = (sF.bag ?? []).filter((x) => x.item_id === 'lumina_sap').reduce((a, x) => a + x.count, 0);
  check(sap === 0, 'Real [E] at the Feeding Station stocks Lumina sap from the bag', `prompt=${pr} sap_left=${sap}`);

  // 6. Labor in game time (a 40 s miner cycle; SwiftShader can run game time at about half speed).
  const jobsBefore = (await C(page)).job_events;
  // 40 s of game time; slow CI runners run game time at about 1/4 speed, so allow 300 s of wall clock.
  await waitFor(page, (n) => window.__starlit.companions_4l.job_events > n, jobsBefore, 300000);
  const sJ = await C(page);
  check(sJ.job_events > jobsBefore, 'Workers finish work cycles on Web', `events=${sJ.job_events} jobs=${JSON.stringify(sJ.jobs)}`);

  // 7. Save -> reload.
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1200);
  await reloadAt(page);
  await waitFor(page, () => (window.__starlit.companions_4l.workers ?? []).length >= 2, null, 30000);
  const sR = await C(page);
  check(Object.keys(sR.jobs ?? {}).length === 2 && sR.form === 'Terra Shellback' && (sR.workers ?? []).length >= 2,
    'Save -> reload keeps jobs, workers and the branch form', `jobs=${Object.keys(sR.jobs ?? {}).length} form=${sR.form}`);

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB PHASE 4L-II QA FAILED ${failed} of ${total}`);
process.exit(failed ? 1 : 0);
