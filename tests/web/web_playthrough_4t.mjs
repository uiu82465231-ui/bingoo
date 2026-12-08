// Phase 4T Web Playthrough QA (QA-J: world exploration loop), real keys and mouse only.
// Fixture tests/fixtures/saves/save_v3_4t_start.json: a new game in the ship, Rescue Lumen claimed,
// Frontier seed 40291 (moss clearing feature at (58-63, 15-17), wetland pond at (57, 8)), calm day.
//   1. leave the ship down the ramp (WASD)          2. walk the forest / quarry road to the Frontier Gate
//   3. cross the z = -3 chunk seam at (40, 0, 1)      4. [M] opens the World Map (Surface)
//   5. real click on the map drops a waypoint         6. follow it on foot until it is reached
//   7. RMB locks the clearing's fibre node, [E] harvests it
//   8. [E] claims the Abandoned Expedition Cache      9. wade into the wetland pond (SWIM), back out
//  10. [Esc] menu -> Sandbox -> Companions -> click the ability: nearby ore nodes pinged
//  11. [E] enter the Luminous Cavern, walk to the Prism Seam, [E] claim it, [E] climb out
//  12. walk back toward base (quarry by the gate), [K] save, page reload
//  13. persistence: waypoint + active, claimed discoveries, harvested node, bag      14. zero console errors
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8798/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIX = new URL('../fixtures/saves/save_v3_4t_start.json', import.meta.url);
const errors = [];
// QAJ_FRESH=1: T13 fresh-save playtest - no fixture, a New Game from an empty browser profile (default seed
// 40291, Standard), the same route; writes playtest_4t.json (agent measurements, not human feedback).
const FRESH = process.env.QAJ_FRESH === '1';
const metrics = { started: Date.now(), distance_m: 0, steps: [], friction: [] };
let lastPos = null;
let failed = 0;
let total = 0;
const check = (ok, name, detail = '') => {
  total++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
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
    await page.waitForTimeout(350);
  }
  return false;
};
const ready = () => !!window.__starlit && !!window.__starlit.exploration_4t && window.__starlit.exploration_4t.version === 1;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const dist2 = (s, x, z) => Math.hypot(x - s.pos[0], z - s.pos[2]);
const walkTo = async (page, x, z, tol = 0.7, steps = 120) => {
  let last = null;
  let stall = 0;
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    if (lastPos && Math.abs(s.pos[1] - lastPos[1]) < 2) metrics.distance_m += Math.hypot(s.pos[0] - lastPos[0], s.pos[2] - lastPos[2]);
    lastPos = s.pos;
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const d = Math.hypot(dx, dz);
    if (d < tol) return true;
    if (last && Math.hypot(s.pos[0] - last[0], s.pos[2] - last[2]) < 0.05) stall++;
    else stall = 0;
    last = s.pos;
    if (stall >= 3) {
      const side = (i % 2 === 0) ? 1 : -1;
      await walkStep(page, -dz / d * 1.5 * side, dx / d * 1.5 * side);
      stall = 0;
      continue;
    }
    const k = d > 0.01 ? Math.max(1, 1.7 / d) : 1;
    await walkStep(page, dx * k, dz * k);
    await page.waitForTimeout(100);
  }
  return dist2(await S(page), x, z) < tol;
};
const walkPath = async (page, pts, tol = 0.8) => {
  for (const [x, z, t] of pts) {
    if (!await walkTo(page, x, z, t ?? tol)) return false;
  }
  return true;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const ex = (s) => s.exploration_4t ?? {};
const steadyPoint = async (page, read) => {
  for (let j = 0; j < 14; j++) {
    const a = read(await S(page));
    await page.waitForTimeout(400);
    const b = read(await S(page));
    if (a && b && a.length >= 2 && Math.hypot(a[0] - b[0], a[1] - b[1]) < 3) return b;
  }
  return null;
};
const saveK = async (page) => {
  const before = await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY);
  await page.keyboard.press('KeyK');
  const ok = await waitFor(page, ([k, b]) => localStorage.getItem(k) !== b, [SAVE_KEY, before], 30000);
  await page.waitForTimeout(300);
  return ok;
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
const pressE = async (page, label, timeout = 6000) => {
  const ok = await waitFor(page, (l) => (window.__starlit.prompt ?? '').includes(l), label, timeout);
  await page.keyboard.press('KeyE');
  return ok;
};
const shot = async (page, name) => page.screenshot({ path: `${outDir}/web_4t_${name}.png` });

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  if (FRESH) {
    await page.evaluate(() => localStorage.clear());
  } else {
    await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, readFileSync(FIX, 'utf8')]);
  }
  await reloadAt(page);
  const s0 = await S(page);
  metrics.start_game_ms = s0.planet?.world_ms ?? 0;
  metrics.start_items = (s0.bag ?? []).reduce((a, x) => a + x.count, 0);
  check(s0.location === 'ship' && dist2(s0, 0, 15.3) < 1.5 && (FRESH || s0.frontier?.world_seed === 40291),
    FRESH ? 'fresh New Game: in the ship, nothing granted' : '4T start fixture: in the ship, Frontier seed 40291', `loc=${s0.location} pos=${s0.pos} bag=${JSON.stringify(s0.bag)}`);

  // 1. Leave the ship down the ramp.
  const ok1 = await walkPath(page, [[0.0, 11.0], [0.0, 9.0]]);
  const s1 = await S(page);
  check(ok1 && s1.location === 'planet' && Math.abs(s1.pos[1]) < 0.3, 'real WASD down the ship ramp: outside on the landing', `loc=${s1.location} pos=${s1.pos}`);
  await shot(page, '01_ship_exit');

  // 2. Through the clearing and the quarry road to the Frontier Gate.
  const ok2 = await walkPath(page, [[6.0, 7.0], [13.0, 5.0], [20.0, 5.0], [28.0, 5.0], [34.5, 5.0], [38.0, 5.0]]);
  const s2 = await S(page);
  check(ok2 && s2.pos[0] > 37.0 && (s2.frontier_rt?.active_count ?? 0) > 0, 'walked the forest and quarry road through the Frontier Gate', `pos=${s2.pos}`);
  await shot(page, '02_frontier_gate');

  // 3. Seam at (40, 0, 1) -> north across z = -3 and back to the road.
  const ok3 = await walkPath(page, [[40.0, 1.0], [40.0, -6.0]]);
  const s3 = await S(page);
  check(ok3 && s3.pos[2] < -5.0 && Math.abs(s3.pos[1]) < 0.3, 'crossed the z = -3 Frontier seam on foot (no fall)', `pos=${s3.pos}`);
  await walkPath(page, [[40.0, 1.0], [44.0, 4.0]]);

  // 4-5. [M] World Map, real click to drop a waypoint at the moss clearing.
  await page.keyboard.press('KeyM');
  const mapOpen = await waitFor(page, () => window.__starlit.phase4j_ui?.open && window.__starlit.phase4j_ui?.map_layer === 'surface' && !!window.__starlit.phase4j_ui?.map_view?.rect, null, 15000);
  check(mapOpen, '[M] opens the World Map on the Surface layer');
  await page.waitForTimeout(1200);
  const view = (await S(page)).phase4j_ui.map_view;
  const target = [60.5, 18.0];
  const px = view.rect[0] + view.origin[0] + (target[0] - view.bounds[0]) * view.scale;
  const py = view.rect[1] + view.origin[1] + (target[1] - view.bounds[1]) * view.scale;
  const n0 = (ex(await S(page)).waypoints ?? []).length;
  await page.mouse.click(px, py);
  await waitFor(page, (n) => (window.__starlit.exploration_4t.waypoints ?? []).length > n, n0, 10000);
  const s5 = await S(page);
  const wp = (ex(s5).waypoints ?? []).slice(-1)[0] ?? {};
  check((ex(s5).waypoints ?? []).length === n0 + 1 && Math.hypot(wp.x - target[0], wp.z - target[1]) < 2.0 && ex(s5).active_waypoint === wp.id,
    'a real click on the map drops the active waypoint where clicked', JSON.stringify(wp));
  await shot(page, '03_world_map_waypoint');
  await page.keyboard.press('Escape');
  await waitFor(page, () => !window.__starlit.phase4j_ui?.open, null, 8000);

  // 6. Follow the waypoint on foot.
  const ok6 = await walkPath(page, [[50.0, 5.0], [55.0, 11.5], [wp.x, wp.z - 0.5, 1.0]]);
  const s6 = await S(page);
  const g6 = ex(s6).guidance ?? {};
  check(ok6 && (g6.distance ?? 99) < 2.5 && (ex(s6).seen ?? []).includes('dsc_1_1_0'), 'followed the waypoint to the moss clearing; the cache registers on the map', `dist=${g6.distance} seen=${ex(s6).seen}`);
  await shot(page, '04_waypoint_reached');

  // 7. RMB the fibre node, E harvest.
  await walkTo(page, 62.1, 16.4, 0.6);
  let locked = false;
  for (let i = 0; i < 3 && !locked; i++) {
    const sp = await steadyPoint(page, (s) => s.points_screen?.fxn_1_1_0);
    if (sp) await page.mouse.click(sp[0], sp[1], { button: 'right' });
    locked = await waitFor(page, () => /Root fiber|Bio filament|Harvest/i.test(window.__starlit.prompt ?? ''), null, 3000);
  }
  const fib0 = bagCount(await S(page), 'root_fiber');
  await page.keyboard.press('KeyE');
  await waitFor(page, (n) => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'root_fiber').reduce((a, x) => a + x.count, 0) > n, fib0, 10000);
  const s7 = await S(page);
  check(locked && bagCount(s7, 'root_fiber') === fib0 + 1, 'RMB lock + [E] harvests the clearing fibre node (+1 Root fiber)', `prompt=${s7.prompt} bag=${JSON.stringify(s7.bag)}`);

  // 8. Claim the expedition cache.
  await walkTo(page, 61.5, 17.9, 0.5);
  const sawInspect = await pressE(page, 'Inspect');
  await waitFor(page, () => (window.__starlit.exploration_4t.claimed ?? []).includes('dsc_1_1_0'), null, 8000);
  const s8 = await S(page);
  check(sawInspect && (ex(s8).claimed ?? []).includes('dsc_1_1_0') && bagCount(s8, 'trail_ration') >= 1, 'real [E] claims the Abandoned Expedition Cache (reward in the bag)', `bag=${JSON.stringify(s8.bag)}`);
  await shot(page, '05_discovery_claim');

  // 9. Wade into the wetland pond and back out.
  await walkPath(page, [[60.0, 11.5], [60.0, 7.8, 0.8]]);
  const swam = await waitFor(page, () => window.__starlit.traverse === 'swim', null, 8000);
  await shot(page, '06_pond_swim');
  await walkPath(page, [[60.0, 11.5]]);
  const s9 = await S(page);
  check(swam && s9.traverse === 'walk' && Math.abs(s9.pos[1]) < 0.3, 'walked into the wetland pond (SWIM) and back onto the bank (WALK)', `traverse=${s9.traverse} pos=${s9.pos}`);

  // 10. Companion ability from the Sandbox menu (real clicks).
  await walkTo(page, 56.0, 4.0, 0.8);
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
  await waitFor(page, () => !!window.__starlit.exploration_4t?.last_ability?.effect, null, 10000);
  const s10 = await S(page);
  const la = ex(s10).last_ability ?? {};
  check(!!bAb && la.effect === 'detect_ore_nodes' && la.detected > 0, `companion ability by real clicks pings nearby ore nodes (${la.detected})`, JSON.stringify(la));
  await shot(page, '07_companion_ability');
  for (let i = 0; i < 3 && (await S(page)).experience_4q?.menu_open; i++) {
    await page.keyboard.press('Escape');
    await page.waitForTimeout(800);
  }

  // 11. Luminous Cavern: in, claim the Prism Seam, out.
  await walkPath(page, [[50.0, 4.0], [46.5, 1.6], [46.0, 1.0, 0.5]]);
  await pressE(page, '');
  const inCave = await waitFor(page, () => !!window.__starlit.cave?.in_cave, null, 30000);
  await page.waitForTimeout(1500);
  const cd = ex(await S(page)).points?.cdsc_l1 ?? [3.2, -40, -2.8];
  await walkTo(page, cd[0], cd[2] + 1.0, 0.5);
  const sawSeam = await pressE(page, 'Prism');
  await waitFor(page, () => (window.__starlit.exploration_4t.claimed ?? []).includes('cdsc_l1'), null, 8000);
  const s11 = await S(page);
  const seamDone = (ex(s11).claimed ?? []).includes('cdsc_l1');
  const seamPending = Object.keys(ex(s11).pending ?? {}).includes('cdsc_l1');
  if (FRESH && seamPending) metrics.friction.push(`${s11?.presentation_4v?.bag_slots ?? (s11?.bag ?? []).length}-slot bag: the cave seam reward did not fit (partial pickup, rest waits at the seam)`);
  check(inCave && sawSeam && (seamDone || (FRESH && seamPending)), '[E] into the cave, [E] claims the Luminous Hall Prism Seam' + (FRESH && seamPending ? ' (partial: bag full)' : ''), `prompt=${s11.prompt} pos=${s11.pos}`);
  await shot(page, '08_cave_discovery');
  await walkTo(page, 0.0, 4.0, 1.2);
  await pressE(page, '');
  const outCave = await waitFor(page, () => !window.__starlit.cave?.in_cave, null, 30000);
  await page.waitForTimeout(800);
  const s11b = await S(page);
  check(outCave && Math.abs(s11b.pos[1]) < 0.3, '[E] climbs back out to the surface', `pos=${s11b.pos}`);

  // 12-13. Back toward base, K, reload, persistence.
  await walkPath(page, [[44.0, 4.0], [36.0, 5.0], [30.0, 5.0]]);
  const sBase = await S(page);
  check(dist2(sBase, 30.0, 5.0) < 1.5, 'walked back through the gate to the quarry by the base', `pos=${sBase.pos}`);
  const saved = await saveK(page);
  const body = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
  await reloadAt(page);
  const s13 = await S(page);
  const e13 = ex(s13);
  const fiberDelta = body?.frontier?.node_deltas?.fxn_1_1_0;
  check(saved && (e13.waypoints ?? []).some((w) => w.id === wp.id) && e13.active_waypoint === wp.id
    && (e13.claimed ?? []).includes('dsc_1_1_0') && ((e13.claimed ?? []).includes('cdsc_l1') || (FRESH && Object.keys(e13.pending ?? {}).includes('cdsc_l1')))
    && bagCount(s13, 'root_fiber') === bagCount(sBase, 'root_fiber') && dist2(s13, 30.0, 5.0) < 1.5,
  '[K] + page reload: waypoint (active), both claimed discoveries, harvested fibre and bag persist (frontier nodes regrow after 45 s)',
  JSON.stringify({ wp: e13.active_waypoint, claimed: e13.claimed, fiberDelta, pos: s13.pos, fiber: bagCount(s13, 'root_fiber') }));
  await shot(page, '09_after_reload');
  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 5).join(' | '));
  const sEnd = await S(page);
  metrics.real_elapsed_s = Math.round((Date.now() - metrics.started) / 1000);
  metrics.game_elapsed_s = Math.round(((sEnd.planet?.world_ms ?? 0) - metrics.start_game_ms) / 1000);
  metrics.seed = sEnd.frontier?.world_seed;
  metrics.sha = sEnd.build_short_sha;
  metrics.items_end = (sEnd.bag ?? []).reduce((a, x) => a + x.count, 0);
  metrics.bag_end = sEnd.bag;
  metrics.discoveries_claimed = ex(sEnd).claimed;
  metrics.discoveries_seen = (ex(sEnd).seen ?? []).length;
  metrics.deaths = body?.deaths ?? null;
  metrics.checks = { passed: total - failed, total };
  if (FRESH) {
    const { writeFileSync } = await import('node:fs');
    writeFileSync(`${outDir}/playtest_4t.json`, JSON.stringify(metrics, null, 2));
    console.log('PLAYTEST ' + JSON.stringify(metrics));
  }
  await context.close();
} catch (e) {
  check(false, 'playthrough ran to the end', String(e?.stack ?? e));
} finally {
  await browser.close();
}
console.log(`WEB 4T: ${total - failed}/${total} passed`);
process.exit(failed === 0 ? 0 : 1);
