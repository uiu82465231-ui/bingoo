// Phase 4U QA-K: Web real-input playthrough on the exported build (Chromium, SwiftShader).
//   node tests/web/web_playthrough_4u.mjs [url] [outdir]
// Fixture tests/fixtures/saves/save_v3_4u_start.json (tools/qa/make_save_fixture_4u.gd): in the ship, seed
// 40291, two Exploration Beacons built but not activated (A landing (6, 17), B Frontier road (52, 5)), the L-1 Soft
// Sediment wall recorded as excavated. Everything else is real keyboard / mouse input:
//   1 boot · 2 main menu · 3 walk + dash · 4 animation + held weapon · 5 LMB weapon attack (+ family sound) ·
//   6 RMB target lock · 7 mining · 8 beacon A activation · 9 inventory [I] · 10 map [M] with beacons ·
//   11 graphics preset (Settings click) · 12 Energy Capsule state · 13 Frontier exploration + beacon B activation ·
//   14 beacon travel B -> A (panel click) · 15 return A -> B · 16 companion ability · 17 cave + Mistfall Grotto ·
//   18 grotto discovery reward · 19 [K] save · 20 page reload · 21 persistence · console / page errors.
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8799/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIX = new URL('../fixtures/saves/save_v3_4u_start.json', import.meta.url);
const A = [6.0, 17.0];
const B = [52.0, 5.0];
const errors = [];
let failed = 0;
let total = 0;
const check = (ok, name, detail = '') => {
  total++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
// 4W-05C timeout integrity -----------------------------------------------------------------------------------------
// A successful run needs ~17 min (historical green run). Nothing may stay silent until the 90 min job timeout: every
// walk has a wall-clock deadline, a watchdog ends the whole script with a diagnostic, and browser cleanup is bounded.
const T_START = Date.now();
const SCRIPT_BUDGET_MS = Number(process.env.QA_4U_BUDGET_MS) || 50 * 60 * 1000;
const bounded = (p, ms, label) => Promise.race([p, new Promise((_, rej) => setTimeout(() => rej(new Error(`${label} timed out after ${ms} ms`)), ms))]);
const notRun = (name, reason) => {
  total++;
  failed++;
  console.log(`NOT RUN ${name} — prerequisite failed: ${reason}`);
};
let pageRef = null;
const KEYS = ['KeyW', 'KeyA', 'KeyS', 'KeyD', 'Space', 'KeyE'];
const releaseInput = async () => {
  if (!pageRef) return;
  for (const k of KEYS) { try { await bounded(pageRef.keyboard.up(k), 2000, 'keyup'); } catch { /* ignore */ } }
};
// Read-only first-failure snapshot (one bounded evaluate, short single line). Never changes game state.
const diag = async (label) => {
  let line = '';
  try {
    if (!pageRef) throw new Error('no page');
    const d = await bounded(pageRef.evaluate(() => {
      const s = window.__starlit ?? {};
      const b = s.beacons_4u ?? {};
      return {
        pos: s.pos, loc: s.location, trav: s.traverse, layer: s.underground_4k?.current_layer, prompt: s.prompt, toast: s.toast, anim: s.anim,
        fps: s.fps, game_t: s.game_time_s, input: s.input_diag, menu: s.experience_4q?.menu_open, ui4j: s.phase4j_ui?.open,
        panel: b.panel_open, beacon_events: b.events, beacon_event_total: b.event_total, busy: b.busy, act: b.activated, travels: b.travels, cave: s.cave?.in_cave, dying: s.dying, mining: s.mining,
        frontier: s.frontier_rt ? { chunks: s.frontier_rt.loaded_chunks ?? s.frontier_rt.chunks ?? null } : null,
        focus: document.hasFocus(), vis: document.visibilityState,
      };
    }), 8000, 'diag evaluate');
    line = JSON.stringify(d).slice(0, 2600);
  } catch (e) { line = `unavailable: ${e.message}`; }
  console.log(`DIAG[${label}] t+${Math.round((Date.now() - T_START) / 1000)}s ${line}`);
};
const watchdog = setTimeout(async () => {
  console.log(`WATCHDOG script budget ${Math.round(SCRIPT_BUDGET_MS / 1000)} s exceeded: aborting with a failure (no silent hang)`);
  await diag('watchdog');
  await releaseInput();
  check(false, 'script finished inside its time budget');
  console.log(`WEB 4U: ${total - failed}/${total} passed (ABORTED by watchdog)`);
  process.exit(2);
}, SCRIPT_BUDGET_MS);
let walkInfo = {};
const findBrowser = () => [process.env.CHROMIUM_EXECUTABLE_PATH].filter(Boolean).find((p) => existsSync(p));
const browser = await chromium.launch({
  ...(findBrowser() ? { executablePath: findBrowser() } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const S = (page) => page.evaluate(() => window.__starlit);
const waitFor = async (page, fn, arg, timeout = 15000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try { if (await page.evaluate(fn, arg)) return true; } catch { /* not yet */ }
    await page.waitForTimeout(300);
  }
  return false;
};
const ready = () => !!window.__starlit && !!window.__starlit.beacons_4u && !!window.__starlit.presentation_4u && window.__starlit.exploration_4t?.version === 1;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const dist2 = (s, x, z) => Math.hypot(x - s.pos[0], z - s.pos[2]);
const walkTo = async (page, x, z, tol = 0.7, steps = 140, maxMs = steps * 1300) => {
  let last = null;
  let stall = 0;
  const t0 = Date.now();
  const s0 = await S(page);
  const start = s0.pos;
  let i = 0;
  let stalls = 0;
  const done = async (ok, why) => {
    const e = await S(page);
    walkInfo = { target: [x, z], start, end: e.pos, steps: i, ms: Date.now() - t0, stalls, why,
      moved: Math.hypot(e.pos[0] - start[0], e.pos[2] - start[2]) };
    return ok;
  };
  for (; i < steps; i++) {
    if (Date.now() - t0 > maxMs) return done(dist2(await S(page), x, z) < tol, 'deadline');
    const s = await S(page);
    const bad = modalNow(s);
    if (bad) {
      console.log(`UNEXPECTED-MODAL while walking to (${x},${z}) step ${i}: ${bad} (not closed, walk aborted)`);
      await diag('unexpected modal during walk');
      await releaseInput();
      return done(false, `unexpected_modal:${bad}`);
    }
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const d = Math.hypot(dx, dz);
    if (d < tol) return done(true, 'reached');
    if (last && Math.hypot(s.pos[0] - last[0], s.pos[2] - last[2]) < 0.05) stall++;
    else stall = 0;
    last = s.pos;
    if (stall >= 3) {
      stalls++;
      const side = (i % 2 === 0) ? 1 : -1;
      await walkStep(page, -dz / d * 1.5 * side, dx / d * 1.5 * side);
      stall = 0;
      continue;
    }
    const k = d > 0.01 ? Math.max(1, 1.7 / d) : 1;
    await walkStep(page, dx * k, dz * k);
    await page.waitForTimeout(90);
  }
  return done(dist2(await S(page), x, z) < tol, 'step cap');
};
let walkDiagDone = false;
const walkPath = async (page, pts, tol = 0.8) => {
  for (let i = 0; i < pts.length; i++) {
    const [x, z, t] = pts[i];
    if (!await walkTo(page, x, z, t ?? tol)) {
      // First-failure diagnostics, captured before downstream steps overwrite the state (once per run).
      console.log(`WALKPATH-FAIL waypoint ${i}/${pts.length} target=(${x},${z}) walk=${JSON.stringify(walkInfo)} t+${Math.round((Date.now() - T_START) / 1000)}s`);
      if (!walkDiagDone) { walkDiagDone = true; await diag(`walkpath waypoint ${i}`); }
      await releaseInput();
      return false;
    }
  }
  return true;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const P = (s) => s.presentation_4u ?? {};
const Bc = (s) => s.beacons_4u ?? {};
const ex = (s) => s.exploration_4t ?? {};
const steadyPoint = async (page, read) => {
  for (let j = 0; j < 14; j++) {
    const a = read(await S(page));
    await page.waitForTimeout(350);
    const b = read(await S(page));
    if (a && b && a.length >= 2 && Math.hypot(a[0] - b[0], a[1] - b[1]) < 3) return b;
  }
  return null;
};
const steadyMenuBtn = async (page, name) => {
  for (let i = 0; i < 35; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    await page.waitForTimeout(250);
    const b = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    if (Array.isArray(a) && Array.isArray(b) && !b[2] && Math.abs(a[0] - b[0]) < 2 && Math.abs(a[1] - b[1]) < 2 && b[0] > 0) return b;
  }
  return null;
};
const steadyBeaconBtn = async (page, name) => {
  for (let i = 0; i < 30; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.beacons_4u?.buttons || {})[n] || null, name);
    await page.waitForTimeout(250);
    const b = await page.evaluate((n) => (window.__starlit?.beacons_4u?.buttons || {})[n] || null, name);
    if (Array.isArray(a) && Array.isArray(b) && b[2] && Math.abs(a[0] - b[0]) < 2 && b[0] > 0) return b;
  }
  return null;
};
// 4Y: E is pressed ONLY when the expected prompt is really showing. The old version pressed E even after the wait timed out; when a
// failed walk left the explorer beside an ACTIVE beacon that stray E opened the Beacon panel and the first-failure snapshot then showed
// a modal that the test itself had created (CI runs 49059436587 and 49084351105).
const pressE = async (page, label, timeout = 6000) => {
  const ok = await waitFor(page, (l) => (window.__starlit.prompt ?? '').includes(l), label, timeout);
  if (!ok) { console.log(`PRESS-E skipped: prompt never contained "${label}" within ${timeout} ms`); return false; }
  await page.keyboard.press('KeyE');
  return true;
};
// 4Y: a modal that appears while WALKING is a finding, never something to close and continue past.
const modalNow = (s) => {
  const mo = s.input_diag?.modal_owners ?? [];
  if (mo.length) return `modal_owners=${JSON.stringify(mo)}`;
  if (s.beacons_4u?.panel_open) return 'beacon_panel_open';
  if (s.phase4j_ui?.open) return 'phase4j_ui_open';
  if (s.experience_4q?.menu_open) return 'main_menu_open';
  return '';
};
const closeMenus = async (page) => {
  for (let i = 0; i < 4; i++) {
    const s = await S(page);
    if (!s.experience_4q?.menu_open && !s.phase4j_ui?.open && !Bc(s).panel_open) return;
    await page.keyboard.press('Escape');
    await page.waitForTimeout(700);
  }
};
const saveK = async (page) => {
  const before = await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY);
  await page.keyboard.press('KeyK');
  const ok = await waitFor(page, ([k, b]) => localStorage.getItem(k) !== b, [SAVE_KEY, before], 30000);
  await page.waitForTimeout(300);
  return ok;
};
const shot = async (page, name) => page.screenshot({ path: `${outDir}/web_4u_${name}.png` });
const beacon = (s, uid) => (Bc(s).beacons ?? []).find((b) => b.uid === uid) ?? {};
const travel = async (page, toUid) => {
  const btn = await steadyBeaconBtn(page, `BeaconGo_${toUid}`);
  if (btn) {
    // Move onto the row first (the cursor can still rest on the same spot from the previous trip).
    await page.mouse.move(btn[0] + 60, btn[1] + 30);
    await page.waitForTimeout(150);
    await page.mouse.move(btn[0], btn[1], { steps: 4 });
    await page.waitForTimeout(150);
    await page.mouse.click(btn[0], btn[1]);
  }
  return !!btn;
};

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  pageRef = page;
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, readFileSync(FIX, 'utf8')]);
  await reloadAt(page);

  // 1. Boot.
  const s0 = await S(page);
  const bs0 = Bc(s0).beacons ?? [];
  check(s0.location === 'ship' && bs0.length === 2 && bs0.every((b) => !b.active) && !!s0.build_sha,
    '1 boot: fixture loaded in the ship, two beacons built, none active', `loc=${s0.location} beacons=${JSON.stringify(bs0)}`);
  const uA = bs0.find((b) => Math.hypot(b.pos[0] - A[0], b.pos[2] - A[1]) < 1)?.uid ?? 'u4s_1';
  const uB = bs0.find((b) => Math.hypot(b.pos[0] - B[0], b.pos[2] - B[1]) < 1)?.uid ?? 'u4s_2';

  // 2. Main menu opens with Esc (and closes).
  await page.keyboard.press('Escape');
  const menuOpen = await waitFor(page, () => window.__starlit.experience_4q?.menu_open === true, null, 12000);
  await shot(page, '01_main_menu');
  await closeMenus(page);
  check(menuOpen && !(await S(page)).experience_4q?.menu_open, '2 [Esc] opens the main menu and closes it again');

  // 3. Walk down the ramp, then dash.
  const ok3 = await walkPath(page, [[0.0, 11.0], [0.0, 9.0], [2.0, 12.0]]);
  const p0 = (await S(page)).pos;
  await page.keyboard.down('KeyD');
  await page.waitForTimeout(120);
  await page.keyboard.press('Space');
  await page.waitForTimeout(260);
  await page.keyboard.up('KeyD');
  const p1 = (await S(page)).pos;
  check(ok3 && (await S(page)).location === 'planet' && Math.hypot(p1[0] - p0[0], p1[2] - p0[2]) > 1.4, '3 real WASD down the ramp + [Space] dash covers ground fast', `dash ${Math.hypot(p1[0] - p0[0], p1[2] - p0[2]).toFixed(2)} m`);

  // 4. Observe the walk animation before releasing the movement key.
  const states = new Set();
  for (const key of ['KeyD', 'KeyA']) {
    await page.keyboard.down(key);
    try {
      if (await waitFor(page, () => window.__starlit.presentation_4u?.anim_state === 'walk', null, 5500)) {
        states.add('walk');
        break;
      }
    } finally {
      await page.keyboard.up(key);
    }
  }
  await waitFor(page, () => window.__starlit.presentation_4u?.anim_state === 'idle', null, 5500);
  const s4 = await S(page);
  states.add(P(s4).anim_state);
  check(states.has('walk') && states.has('idle') && P(s4).weapon_id === 'pulse_rifle' && P(s4).weapon_visible,
    '4 explorer animates idle / walk and holds the equipped Pulse Rifle', `states=${[...states]} weapon=${P(s4).weapon_id}/${P(s4).weapon_visible}`);
  await shot(page, '02_explorer_weapon');

  // 5. LMB attack (empty ground) -> shot + family sound request.
  const w0 = P(s4).sfx?.wpn_pulse ?? 0;
  const sc = s4.screen;
  // LMB is held to fire (a quick click on empty ground can be a move order).
  await page.mouse.move(sc[0] + 220, sc[1] - 60);
  await page.waitForTimeout(250);
  await page.mouse.down({ button: 'left' });
  const fired = await waitFor(page, (n) => (window.__starlit.presentation_4u?.sfx?.wpn_pulse ?? 0) > n, w0, 6000);
  await page.mouse.up({ button: 'left' });
  await page.waitForTimeout(300);
  check(fired, '5 LMB fires the Pulse Rifle and its own sound is requested');

  // 6-7. Mining: RMB lock on the landing ore, E mines.
  await walkTo(page, 6.4, 10.5, 0.6);
  let locked = false;
  for (let i = 0; i < 3 && !locked; i++) {
    const sp = await steadyPoint(page, (s) => s.points_screen?.cyan_landing_b);
    if (sp) await page.mouse.click(sp[0], sp[1], { button: 'right' });
    locked = await waitFor(page, () => /Mine|Cyan/i.test(window.__starlit.prompt ?? ''), null, 3000);
  }
  check(locked, '6 RMB target lock on the landing ore (prompt shows it)', (await S(page)).prompt);
  const c0 = bagCount(await S(page), 'ore_cyan');
  await page.keyboard.press('KeyE');
  const mined = await waitFor(page, (n) => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'ore_cyan').reduce((a, x) => a + x.count, 0) > n, c0, 12000);
  check(mined, '7 [E] mines cyan ore into the bag');
  await page.mouse.click(640, 200, { button: 'right' });

  // 8. Beacon A: walk up, E activates.
  await walkTo(page, A[0], A[1] + 1.3, 0.6);
  const sawAct = await pressE(page, 'Activate');
  await waitFor(page, (u) => (window.__starlit.beacons_4u.activated ?? []).includes(u), uA, 8000);
  const s8 = await S(page);
  check(sawAct && Bc(s8).activated.includes(uA) && beacon(s8, uA).visual, '8 [E] activates Exploration Beacon A (world visual, mint)', `prompt=${s8.prompt}`);
  await shot(page, '03_beacon_a');

  // 9. Inventory [I].
  await page.keyboard.press('KeyI');
  const inv = await waitFor(page, () => window.__starlit.phase4j_ui?.open === true, null, 8000);
  await shot(page, '04_inventory');
  const tab9 = (await S(page)).phase4j_ui?.tab;
  await closeMenus(page);
  check(inv, '9 [I] opens the inventory window', `tab=${tab9}`);

  // 10. Map [M]: World Map with beacons.
  await page.keyboard.press('KeyM');
  const mapOpen = await waitFor(page, () => window.__starlit.phase4j_ui?.open && window.__starlit.phase4j_ui?.map_layer === 'surface', null, 10000);
  await page.waitForTimeout(800);
  await shot(page, '05_world_map');
  await closeMenus(page);
  check(mapOpen, '10 [M] opens the Surface World Map (beacons drawn)');

  // 11. Graphics preset via Settings (real clicks).
  const g0 = P(await S(page)).graphics_preset;
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.experience_4q?.menu_open === true, null, 10000);
  const bSet = await steadyMenuBtn(page, 'Menu_settings');
  if (bSet) await page.mouse.click(bSet[0], bSet[1]);
  await waitFor(page, () => window.__starlit.experience_4q?.screen === 'settings', null, 8000);
  const bG = await steadyMenuBtn(page, 'Menu_set_gfx');
  if (bG) await page.mouse.click(bG[0], bG[1]);
  await waitFor(page, (g) => window.__starlit.presentation_4u?.graphics_preset !== g, g0, 8000);
  const s11 = await S(page);
  await shot(page, '06_settings_graphics');
  await closeMenus(page);
  check(!!bG && P(s11).graphics_preset !== g0 && ['low', 'medium', 'high'].includes(P(s11).graphics_preset), `11 Settings click cycles the graphics preset (${g0} -> ${P(s11).graphics_preset})`, `particles=${P(s11).particle_scale}`);

  // 12. Energy Capsule state is exposed (not built yet on this save).
  const cap = s11.guardians_4r?.capsule_state ?? null;
  check(cap !== null, '12 Guardian Energy Capsule state is live in the build', JSON.stringify(cap)?.slice(0, 160));

  // 13. Frontier: walk to beacon B, activate.
  const ok13 = await walkPath(page, [[6.0, 10.5], [6.0, 7.0], [13.0, 5.0], [20.0, 5.0], [28.0, 5.0], [34.5, 5.0], [38.0, 5.0], [44.0, 4.0], [48.0, 5.0], [B[0] - 1.35, B[1], 0.5]]);
  const sawActB = ok13 ? await pressE(page, 'Activate') : false;   // 4Y: no stray E after a failed walk
  await waitFor(page, (u) => (window.__starlit.beacons_4u.activated ?? []).includes(u), uB, 8000);
  const bDone = ok13 && sawActB && Bc(await S(page)).activated.includes(uB);
  check(bDone, '13 walked into the Frontier and activated beacon B', bDone ? '' : `walkOk=${ok13} sawActivatePrompt=${sawActB} prompt=${JSON.stringify((await S(page)).prompt)} walk=${JSON.stringify(walkInfo)}`);
  if (!bDone) {
    // Capture the state NOW (before steps 14+ can overwrite it) and release held input.
    await diag('step13 first failure');
    await releaseInput();
  }

  if (!bDone) {
    notRun('14 E at beacon B -> destination panel -> click Beacon A: arrived beside A on the ground', 'step 13 (beacon B activated) failed');
    notRun('15 return travel A -> B', 'step 13 (beacon B activated) failed');
  } else {
    // 14. Travel B -> A through the panel.
    await page.waitForTimeout(600);
    const sawTravel = await pressE(page, 'Fast travel');
    const panel = await waitFor(page, () => window.__starlit.beacons_4u.panel_open === true, null, 8000);
    await shot(page, '07_beacon_panel');
    const t0 = Bc(await S(page)).travels;
    const clicked = await travel(page, uA);
    const arrivedA = await waitFor(page, ([x, z]) => Math.hypot(window.__starlit.pos[0] - x, window.__starlit.pos[2] - z) < 3.2, A, 15000);
    await page.waitForTimeout(600);
    const s14 = await S(page);
    check(sawTravel && panel && clicked && arrivedA && Bc(s14).travels === t0 + 1 && !Bc(s14).panel_open && Math.abs(s14.pos[1]) < 0.4,
      '14 E at beacon B -> destination panel -> click Beacon A: arrived beside A on the ground', `pos=${s14.pos}`);
    await shot(page, '08_arrived_a');

    // 15. Return A -> B (arrival is on the first free spot around B).
    await walkTo(page, A[0], A[1] + 1.3, 0.6);
    await page.waitForTimeout(800);
    const sawT2 = await pressE(page, 'Fast travel', 10000);
    const panel2 = await waitFor(page, () => window.__starlit.beacons_4u.panel_open === true, null, 8000);
    const s15a = await S(page);
    await shot(page, '07b_beacon_panel_second');
    const clicked2 = await travel(page, uB);
    await page.waitForTimeout(1500);
    const s15b = await S(page);
    const arrivedB = await waitFor(page, ([x, z]) => Math.hypot(window.__starlit.pos[0] - x, window.__starlit.pos[2] - z) < 3.2, B, 15000);
    const s15 = await S(page);
    check(arrivedB && Bc(s15).travels === t0 + 2, '15 return travel A -> B', `pos=${s15.pos} sawPrompt=${sawT2} panel=${panel2} clicked=${clicked2} prompt=${s15a.prompt} buttons=${JSON.stringify(Bc(s15a).buttons)} last=${JSON.stringify(Bc(s15a).last)} go=${Bc(s15b).go_calls} last_go=${JSON.stringify(Bc(s15b).last_go)} busy=${Bc(s15b).busy} open=${Bc(s15b).panel_open}`);

  }

  // 16. Companion ability (Sandbox menu, real clicks).
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.experience_4q?.menu_open === true, null, 12000);
  const bS4 = await steadyMenuBtn(page, 'Menu_sandbox_4s');
  if (bS4) await page.mouse.click(bS4[0], bS4[1]);
  await waitFor(page, () => window.__starlit.experience_4q?.screen === 'sandbox_4s', null, 10000);
  const tComp = await steadyMenuBtn(page, 'S4Tab_companions');
  if (tComp) await page.mouse.click(tComp[0], tComp[1]);
  await waitFor(page, () => window.__starlit.experience_4q?.s4s_tab === 'companions', null, 10000);
  const bAb = await steadyMenuBtn(page, 'S4CompAbil');
  if (bAb) await page.mouse.click(bAb[0], bAb[1]);
  const ab = await waitFor(page, () => !!window.__starlit.exploration_4t?.last_ability?.effect, null, 10000);
  await closeMenus(page);
  check(!!bAb && ab, '16 companion ability by real clicks', JSON.stringify(ex(await S(page)).last_ability));

  if (!bDone) {
    for (const n of ['17 real WASD from the cave hall into the Mistfall Grotto (waterfall chamber)', '18 [E] claims the Mistfall Grotto Spring', '19 [K] saves', '20 page reload boots the saved game', '21 persistence: both beacons active, travel count, grotto claim, cave position and graphics preset kept']) notRun(n, 'step 13 (beacon B activated) failed; the cave route and persistence checks assume the Frontier trip');
  } else {
    // 17. Cave + Mistfall Grotto.
    // Under software rendering in CI each step is slow: walk the mouth approach with a larger step budget, wait
    // for the real cave prompt, and retry once before giving up (never walk cave coordinates on the surface).
    let inCave = false;
    for (let attempt = 0; attempt < 2 && !inCave; attempt++) {
      for (const [x, z, tol] of [[50.0, 4.0, 0.8], [46.5, 1.6, 0.8], [46.0, 1.0, 0.5]]) await walkTo(page, x, z, tol, 320, 240000);
      if (await pressE(page, 'Enter Luminous Cavern', 15000)) {
        inCave = await waitFor(page, () => !!window.__starlit.cave?.in_cave, null, 30000);
      }
    }
    await page.waitForTimeout(1500);
    if (!inCave) {
      check(false, '17 real WASD from the cave hall into the Mistfall Grotto (waterfall chamber)', `never entered the cave: pos=${(await S(page)).pos} prompt=${(await S(page)).prompt}`);
      throw new Error('cave not entered');
    }
    const gr = P(await S(page)).grotto ?? {};
    const gz = gr.exit ? gr.exit[1] : -4.0;
    const okG = await walkPath(page, [[10.0, -4.0], [16.0, -4.0], [22.0, gz], [30.0, gz], [34.0, gz], [40.0, gz + 2.0]], 0.9);
    const s17 = await S(page);
    const room = gr.room ?? [36, -12, 16, 16];
    const inRoom = s17.pos[0] > room[0] && s17.pos[0] < room[0] + room[2] && s17.pos[2] > room[1] && s17.pos[2] < room[1] + room[3];
    check(inCave && gr.wall_open && okG && inRoom, '17 real WASD from the cave hall into the Mistfall Grotto (waterfall chamber)', `pos=${s17.pos} room=${room}`);
    await shot(page, '09_mistfall_grotto');

    // 18. Grotto discovery reward.
    const wf = ex(await S(page)).points?.cdsc_wf;
    if (wf) await walkTo(page, wf[0], wf[2] + 1.0, 0.5);
    const sawWf = await pressE(page, 'Mistfall');
    await waitFor(page, () => (window.__starlit.exploration_4t.claimed ?? []).includes('cdsc_wf') || Object.keys(window.__starlit.exploration_4t.pending ?? {}).includes('cdsc_wf'), null, 8000);
    const s18 = await S(page);
    const wfDone = (ex(s18).claimed ?? []).includes('cdsc_wf') || Object.keys(ex(s18).pending ?? {}).includes('cdsc_wf');
    check(!!wf && sawWf && wfDone, '18 [E] claims the Mistfall Grotto Spring', `prompt=${s18.prompt} bag=${JSON.stringify(s18.bag)}`);

    // 19-21. Save, reload, persistence.
    const saved = await saveK(page);
    check(saved, '19 [K] saves');
    const before = await S(page);
    await reloadAt(page);
    const s21 = await S(page);
    check(true, '20 page reload boots the saved game');
    check(Bc(s21).activated.includes(uA) && Bc(s21).activated.includes(uB) && Bc(s21).travels === Bc(before).travels
      && ((ex(s21).claimed ?? []).includes('cdsc_wf') || Object.keys(ex(s21).pending ?? {}).includes('cdsc_wf'))
      && s21.cave?.in_cave === true && dist2(s21, before.pos[0], before.pos[2]) < 1.6 && P(s21).graphics_preset === P(before).graphics_preset,
    '21 persistence: both beacons active, travel count, grotto claim, cave position and graphics preset kept',
    JSON.stringify({ act: Bc(s21).activated, tr: Bc(s21).travels, pos: s21.pos, gfx: P(s21).graphics_preset }));
    await shot(page, '10_after_reload');
  }
  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 5).join(' | '));
  await context.close();
} catch (e) {
  check(false, 'playthrough ran to the end', String(e?.stack ?? e));
} finally {
  await releaseInput();
  try { await bounded(browser.close(), 30000, 'browser.close'); } catch (e) { console.log(`browser cleanup: ${e.message}`); }
  clearTimeout(watchdog);
}
console.log(`WEB 4U: ${total - failed}/${total} passed`);
process.exit(failed === 0 ? 0 : 1);
