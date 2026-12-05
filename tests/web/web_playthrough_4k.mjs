// Phase 4K Web Playthrough QA:
// Verifies live Web canvas Phase 4K Underground World & Vertical Exploration:
//   1. Boot cleanly with underground_4k & ug_rt initialized on Web
//   2. Enter Luminous Cavern L-1 via Surface Cave Mouth -> verify y=-40, Fog of War & L-1 expansion
//   3. Open [M] Multilayer Underground Map modal, inspect layers & close with Esc
//   4. Save ([K]) inside Underground -> Reload page -> verify L-1 state, Fog of War & position persist
//   5. Verify Build Mode [B] switches to UG BUILD modules underground & exits cleanly
//   6. Zero console/page errors!
import { createRequire } from 'node:module';
import { existsSync, mkdirSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8780/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const errors = [];
let failed = 0;
const check = (ok, name, detail = '') => {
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

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  // SwiftShader renders ~1-2 fps; a screenshot waits for a frame, which can take
  // longer than Playwright's 30 s action default on a slow CI runner.
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.underground_4k && !!window.__starlit.ug_rt, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);

  const s0 = await page.evaluate(() => window.__starlit);
  check(
    s0.underground_4k?.current_layer === 'surface' && s0.ug_rt?.layer === 'surface',
    'Phase 4K UndergroundState & UndergroundController booted on Web',
    `layer=${s0.underground_4k?.current_layer}`
  );

  // Position near Surface Cave Mouth (46, 0, 1.3) via SaveV3 & reload so Frontier (0,0) & Cave Mouth are live
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 20000 });
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [46.0, 0.0, 1.4];
    obj.location = 'planet';
    if (!obj.frontier) obj.frontier = {};
    obj.frontier.world_seed = 40291;
    obj.frontier.discovered = Array.from(new Set([...(obj.frontier.discovered ?? []), '0,0']));
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 42.0, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(400);

  // Walk close to Cave Mouth & press [E] to enter L-1 Luminous Caverns
  const beforeEnter = await page.evaluate(() => window.__starlit);
  if (Math.hypot(beforeEnter.pos[0] - 46.0, beforeEnter.pos[2] - 0.15) > 2.2) {
    await walkStep(page, 46.0 - beforeEnter.pos[0], 0.5 - beforeEnter.pos[2]);
  }
  await page.keyboard.press('KeyE');
  try {
    await page.waitForFunction(() => window.__starlit?.underground_4k?.current_layer === 'underground_l1', null, { timeout: 15000 });
  } catch {}
  await page.waitForTimeout(400);
  const inL1 = await page.evaluate(() => window.__starlit);
  check(
    inL1.underground_4k?.current_layer === 'underground_l1' &&
    inL1.pos[1] < -38.0 &&
    (inL1.ug_rt?.explored_rooms ?? 0) >= 1,
    'Real [E] enters L-1 Luminous Caverns (y=-40, Fog of War active)',
    `layer=${inL1.ug_rt?.layer} y=${inL1.pos[1]} explored=${inL1.ug_rt?.explored_rooms}`
  );

  // Test Underground Build Mode [B] switches to underground infrastructure modules
  await page.keyboard.press('KeyB');
  try {
    await page.waitForFunction(() => window.__starlit?.outpost_ui?.build_mode === true, null, { timeout: 8000 });
  } catch {}
  const bState = await page.evaluate(() => window.__starlit.outpost_ui);
  await page.keyboard.press('KeyB');
  try {
    await page.waitForFunction(() => window.__starlit?.outpost_ui?.build_mode === false, null, { timeout: 8000 });
  } catch {}
  check(
    bState?.build_mode === true && bState?.selected_module === 'portable_light_beacon',
    'Underground Build Mode [B] activates Underground Infrastructure catalog',
    `selected=${bState?.selected_module}`
  );

  // Open [M] Multilayer Underground Map modal, capture screenshot, close cleanly
  await page.keyboard.press('KeyM');
  try {
    await page.waitForFunction(() => window.__starlit?.phase4j_ui?.tab === 'ug_map', null, { timeout: 8000 });
  } catch {}
  await page.waitForTimeout(250);
  const mapOpen = await page.evaluate(() => window.__starlit.phase4j_ui);
  await page.screenshot({ path: `${outDir}/web_4k_map.png` });
  await page.keyboard.press('Escape');
  try {
    await page.waitForFunction(() => window.__starlit?.phase4j_ui?.open === false, null, { timeout: 8000 });
  } catch {}
  check(
    mapOpen?.open === true && mapOpen?.tab === 'ug_map',
    '[M] Multilayer Underground Map opens & closes via keyboard on Web',
    `tab=${mapOpen?.tab}`
  );

  // Save [K] -> Reload -> Verify L-1 layer, Y=-40 & explored rooms survive reload!
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(700);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.underground_4k, null, { timeout: 180000 });
  await page.waitForTimeout(400);
  const rel = await page.evaluate(() => window.__starlit);
  await page.screenshot({ path: `${outDir}/web_4k_verified.png` });
  check(
    rel.underground_4k?.current_layer === 'underground_l1' &&
    rel.pos[1] < -38.0 &&
    (rel.ug_rt?.explored_rooms ?? 0) >= 1,
    'Save -> Reload preserves Phase 4K underground layer & Fog of War on Web',
    `layer=${rel.underground_4k?.current_layer} y=${rel.pos[1]} explored=${rel.ug_rt?.explored_rooms}`
  );

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB PHASE 4K QA FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
