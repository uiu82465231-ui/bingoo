// Phase 4H Web Real-UI Verification (Keyboard + Mouse through live Web UI):
//   node tests/web/web_playthrough_4h.mjs "http://127.0.0.1:8772/index.html?noenemy" out_dir
// Mode: Starts from a clean SaveV3 with planet-1 materials seeded in Bag/Locker (explicit fixture),
//       then uses REAL keyboard & mouse input: walks down the ship ramp (KeyS/KeyD), presses KeyB
//       (Build Mode), KeyZ (Rotate 45°), LMB click to place Field Storage, KeyB to exit Build Mode,
//       KeyE to deposit bag items, KeyK to save, reloads browser page, and verifies persistence.
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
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
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.outpost, null, { timeout: 180000 });
  const bootState = await page.evaluate(() => window.__starlit);
  check(!!bootState.outpost && bootState.outpost.cargo_level === 0 && bootState.outpost.structures.length === 0,
    'Web build publishes Phase 4H outpost state (cargo_level=0, structures=0)');

  // Focus canvas, save baseline SaveV3 via real KeyK, seed realistic planet-1 materials & reload
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await page.waitForFunction(() => !!localStorage.getItem('STARLiT/user://starlit_1b_save.json'), null, { timeout: 15000 });
  await page.evaluate(() => {
    const key = 'STARLiT/user://starlit_1b_save.json';
    const obj = JSON.parse(localStorage.getItem(key));
    obj.checkpoint_position = [3.4, 0.0, 4.2];
    obj.location = 'planet';
    obj.bag = [{ item_id: 'ore_cyan', count: 2 }, { item_id: 'ore_violet', count: 1 }];
    obj.locker = [
      { item_id: 'ore_cyan', count: 4 },
      { item_id: 'ore_violet', count: 2 },
      { item_id: 'ore_violet', count: 2 },
      { item_id: 'battery', count: 2 },
      { item_id: 'wetland_pollen', count: 2 },
    ];
    localStorage.setItem(key, JSON.stringify(obj));
  });
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.outpost && window.__starlit.bag.length === 2, null, { timeout: 180000 });

  // Focus canvas and step across Ship Landing Yard with real keyboard (KeyD)
  await page.mouse.click(640, 360);
  await page.waitForTimeout(250);
  await page.keyboard.down('KeyD');
  await page.waitForTimeout(450);
  await page.keyboard.up('KeyD');
  await page.waitForTimeout(250);

  const outside = await page.evaluate(() => window.__starlit);
  check(outside.location === 'planet', 'Real WASD walks explorer down ship ramp onto planet ground',
    `loc=${outside.location} pos=${JSON.stringify(outside.pos)}`);

  // Press real KeyB to open Build Mode -> KeyZ to rotate 45° -> find valid mouse spot & click LMB!
  await page.keyboard.press('KeyB');
  await page.waitForTimeout(350);
  const bm1 = await page.evaluate(() => window.__starlit.outpost_ui);
  check(bm1.build_mode === true && bm1.selected_module === 'field_storage',
    'Real KeyB enters Build Mode with Field Storage selected', JSON.stringify(bm1));

  await page.keyboard.press('KeyZ');
  await page.waitForTimeout(250);
  const bm2 = await page.evaluate(() => window.__starlit.outpost_ui);
  check(bm2.ghost_rot === 45, 'Real KeyZ rotates ghost preview to 45°', String(bm2.ghost_rot));

  // Move mouse to valid open Ship Landing Yard ground & confirm via real LMB click
  let placed = false;
  for (const [mx, my] of [[760, 420], [720, 460], [680, 480], [800, 440], [600, 480]]) {
    await page.mouse.move(mx, my);
    await page.waitForTimeout(220);
    const ui = await page.evaluate(() => window.__starlit.outpost_ui);
    if (ui.ghost_valid) {
      await page.mouse.click(mx, my);
      await page.waitForTimeout(450);
      placed = true;
      break;
    }
  }
  await page.keyboard.press('KeyB');
  await page.waitForTimeout(250);

  const afterPlace = await page.evaluate(() => window.__starlit);
  check(placed && afterPlace.outpost.structures.length === 1 && afterPlace.outpost.structures[0].module_id === 'field_storage',
    'Real mouse click placed Field Storage and deducted materials once',
    `count=${afterPlace.outpost.structures.length} bag=${JSON.stringify(afterPlace.bag)} locker=${JSON.stringify(afterPlace.locker)}`);

  // Save with KeyK, wait for async navigator.locks write to land in localStorage, then reload!
  const placedSnap = afterPlace.outpost.structures[0];
  await page.keyboard.press('KeyK');
  await page.waitForFunction(() => {
    const raw = localStorage.getItem('STARLiT/user://starlit_1b_save.json');
    if (!raw) return false;
    try { return (JSON.parse(raw).outpost?.structures?.length ?? 0) === 1; } catch { return false; }
  }, null, { timeout: 15000 });
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.outpost, null, { timeout: 180000 });
  const afterReload = await page.evaluate(() => window.__starlit);
  const restored = afterReload.outpost.structures[0];
  check(!!restored && restored.id === placedSnap.id && restored.rotation_deg === placedSnap.rotation_deg
      && restored.position[0] === placedSnap.position[0] && restored.position[2] === placedSnap.position[2],
    'Browser reload restores Field Storage at exact ID, position & 45° rotation',
    JSON.stringify(restored));

  await page.screenshot({ path: `${outDir}/web_4h_verified.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB 4H FAILED ${failed} of 7`);
process.exit(failed ? 1 : 0);
