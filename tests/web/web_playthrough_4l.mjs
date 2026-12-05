// Phase 4L Web Playthrough QA (creatures & companions), real keys and mouse:
//   1. Boot: companions_4l state on Web, roster empty
//   2. Nest: stand at the forest nest, real [E] takes an egg
//   3. Frontier pond wildlife: real RMB lock -> OBSERVED -> held -> SCANNED
//   4. Real [Y] capture with Capture Capsules (retries, capsules spent)
//   5. Real [H] opens the Companion tab; real mouse click "Set active companion"
//      (no click-through: no move order, no shot); Esc closes
//   6. The companion actor follows the explorer across WASD steps
//   7. Save [K] -> reload: roster, active companion and egg persist
//   8. Zero console/page errors
import { createRequire } from 'node:module';
import { existsSync, mkdirSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8788/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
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
const capsules = (st) => (st.bag ?? []).filter((x) => x.item_id === 'capture_capsule_basic').reduce((a, x) => a + x.count, 0);
const S = (page) => page.evaluate(() => window.__starlit);
const waitFor = async (page, fn, arg, timeout = 15000) => {
  try { await page.waitForFunction(fn, arg, { timeout }); return true; } catch { return false; }
};
const editSave = (page, fn) => page.evaluate(([k, src]) => {
  const obj = JSON.parse(localStorage.getItem(k));
  (new Function('obj', src))(obj);
  localStorage.setItem(k, JSON.stringify(obj));
}, [SAVE_KEY, fn]);
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.companions_4l, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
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
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.companions_4l, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  const s0 = await S(page);
  // Phase 4M adds the Shallow Glow Reef nest (underwater, surface layer): 3 -> 4 by design.
  check(s0.companions_4l.roster === 0 && s0.companions_4l.nests.length === 4 && s0.companions_4l.nests.includes('nest_reef_a'),
    'Phase 4L companions booted on Web (3 land nests + the reef nest)',
    `roster=${s0.companions_4l.roster} nests=${JSON.stringify(s0.companions_4l.nests)}`);

  // 2. Nest egg with a real E.
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  await editSave(page, `obj.checkpoint_position = [9.0, 0.0, 12.5]; obj.location = 'planet';`);
  await reloadAt(page);
  let sN = await S(page);
  if (Math.hypot(sN.pos[0] - 9.0, sN.pos[2] - 12.4) > 0.9) await walkStep(page, 9.0 - sN.pos[0], 12.4 - sN.pos[2]);
  await page.keyboard.press('KeyE');
  await waitFor(page, () => window.__starlit.companions_4l.eggs >= 1, null, 12000);
  sN = await S(page);
  check(sN.companions_4l.eggs === 1, 'Real [E] at the forest nest takes one egg', `eggs=${sN.companions_4l.eggs} pos=${JSON.stringify(sN.pos)}`);

  // 3-4. Frontier pond wildlife: lock, scan, capture.
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(800);
  await editSave(page, `obj.checkpoint_position = [58.0, 0.0, 5.5]; obj.location = 'planet';
    obj.frontier = { world_seed: 40291, generator_version: 1, discovered: ['0,0', '1,0', '2,0'], node_deltas: {} };
    obj.bag = (obj.bag || []).filter((s) => s.item_id !== 'capture_capsule_basic');
    obj.bag.push({ item_id: 'capture_capsule_basic', count: 5 }, { item_id: 'capture_capsule_basic', count: 5 });`);
  await reloadAt(page);
  await waitFor(page, () => window.__starlit.pos[0] > 55.0, null, 60000);
  const sP = await S(page);
  check(sP.pos[0] > 50.0 && sP.companions_4l.eggs === 1, 'Edited save loads at the frontier pond (egg kept)', `pos=${JSON.stringify(sP.pos)} eggs=${sP.companions_4l.eggs}`);
  await waitFor(page, () => !!window.__starlit.companions_4l.wild?.screen, null, 60000);
  let locked = '';
  let scanned = false;
  let captured = false;
  let spent = 0;
  for (let round = 0; round < 8 && !captured; round++) {
    const cur = await S(page);
    const w = cur.companions_4l.wild;
    if (!w || !w.screen) { await page.waitForTimeout(1500); continue; }
    if (w.dist > 8.0) {
      // Step toward it so the capture range (9 m) holds while it wanders.
      await walkStep(page, (w.screen[0] - cur.screen[0]) / 50, (w.screen[1] - cur.screen[1]) / 40);
      continue;
    }
    await page.mouse.click(w.screen[0], w.screen[1], { button: 'right' });
    await waitFor(page, (n) => window.__starlit.locked_target === n, w.name, 4000);
    const l = await S(page);
    if (l.locked_target !== w.name) continue;
    locked = w.name;
    const sid = w.species;
    await page.mouse.move(640, 690);
    scanned = scanned || await waitFor(page, (s) => window.__starlit.companions_4l.discovery[s] === 'scanned', sid, 60000);
    // Several throws while it stays locked (a failed try makes it wary: lower odds).
    for (let k = 0; k < 4 && !captured; k++) {
      const st = await S(page);
      if (st.locked_target !== w.name) break;
      const before = capsules(st);
      await page.keyboard.press('KeyY');
      await waitFor(page, (n) => { const b = (window.__starlit.bag ?? []).filter((x) => x.item_id === 'capture_capsule_basic').reduce((a, x) => a + x.count, 0); return b < n; }, before, 8000);
      const after = await S(page);
      spent += before - capsules(after);
      captured = after.companions_4l.roster >= 1;
    }
  }
  const sC = await S(page);
  await page.screenshot({ path: `${outDir}/web_4l_capture.png` });
  check(locked !== '', 'Real RMB locks a frontier creature', `locked=${locked}`);
  check(scanned, 'Held lock scans the species (SCANNED)', JSON.stringify(sC.companions_4l.discovery));
  check(captured && spent >= 1, 'Real [Y] captures it with Capture Capsules', `roster=${sC.companions_4l.roster} spent=${spent} last=${sC.companions_4l.last_capture} locked=${sC.locked_target}`);

  // 5. Companion UI with real H and a real mouse click.
  await page.keyboard.press('KeyH');
  await waitFor(page, () => window.__starlit.phase4j_ui?.tab === 'companions', null, 8000);
  await waitFor(page, () => !!window.__starlit.phase4j_ui?.comp_buttons?.Act_summon_, null, 8000);
  const ui = await S(page);
  await page.screenshot({ path: `${outDir}/web_4l_companion_ui.png` });
  const btn = ui.phase4j_ui.comp_buttons?.Act_summon_;
  const posBefore = ui.pos;
  if (btn) await page.mouse.click(btn[0], btn[1]);
  await waitFor(page, () => window.__starlit.companions_4l.active !== '', null, 10000);
  await page.waitForTimeout(800);
  const sU = await S(page);
  check(ui.phase4j_ui.open && ui.phase4j_ui.tab === 'companions' && !!btn, 'Real [H] opens the Companion tab with its actions', `btn=${JSON.stringify(btn)}`);
  check(sU.companions_4l.active !== '' && sU.companions_4l.status === 'active', 'Real click on "Set active companion" summons it',
    `active=${sU.companions_4l.active} msg=${sU.phase4j_ui.comp_msg}`);
  check(Math.hypot(sU.pos[0] - posBefore[0], sU.pos[2] - posBefore[2]) < 0.3, 'No click-through: the explorer did not move');
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.phase4j_ui?.open === false, null, 8000);

  // 6. Follow across WASD steps.
  await waitFor(page, () => window.__starlit.companions_4l.actor === true, null, 10000);
  for (let i = 0; i < 4; i++) await walkStep(page, -1.6, 0.4);
  await page.waitForTimeout(4000);
  const sF = await S(page);
  await page.screenshot({ path: `${outDir}/web_4l_follow.png` });
  check(sF.companions_4l.actor && sF.companions_4l.actor_dist >= 0 && sF.companions_4l.actor_dist < 5.0,
    'Companion actor follows the explorer on Web', `dist=${sF.companions_4l.actor_dist}`);

  // 7. Save -> reload.
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1000);
  await reloadAt(page);
  await waitFor(page, () => window.__starlit.companions_4l.actor === true, null, 20000);
  const sR = await S(page);
  check(sR.companions_4l.roster >= 1 && sR.companions_4l.active === sU.companions_4l.active && sR.companions_4l.eggs === 1 && sR.companions_4l.actor,
    'Save -> reload keeps roster, active companion and egg', `roster=${sR.companions_4l.roster} active=${sR.companions_4l.active} eggs=${sR.companions_4l.eggs}`);

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB PHASE 4L QA FAILED ${failed} of ${total}`);
process.exit(failed ? 1 : 0);
