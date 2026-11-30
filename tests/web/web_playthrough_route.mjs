// Phase 3 forest route Web playthrough with real keyboard/mouse input
// (Chromium, fresh profile, new game):
//   ship -> river glade (west of the landing) -> E fruit -> swim the river
//   -> Shift dash and right-click on the far bank -> E spring -> E ladder,
//   climb -> C craft a ration at the lookout, R eat -> K + reload on the deck
//   -> E climb down -> into the river, K + reload (back on a bank) -> ship.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_route.mjs "http://localhost:8000/index.html?noenemy" out_dir
//
// Needs `playwright`.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const here = dirname(fileURLToPath(import.meta.url));
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const results = [];
const t0 = Date.now();
const log = (...a) => console.log(`[${((Date.now() - t0) / 1000).toFixed(0)}s]`, ...a);
const check = (ok, name, detail = '') => {
  results.push({ ok, name, detail });
  log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
  return ok;
};

const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_EXECUTABLE_PATH,
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
const errors = [];
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', (e) => errors.push(String(e)));

const S = () => page.evaluate(() => window.__starlit ?? null);
const sleep = (ms) => page.waitForTimeout(ms);
async function boot() {
  await page.waitForFunction(() => window.__starlit !== undefined, null, { timeout: 240000 });
  await sleep(1500);
  await page.mouse.click(640, 120);
  await sleep(300);
}
async function waitFor(pred, timeoutMs = 60000, label = '') {
  const end = Date.now() + timeoutMs;
  while (Date.now() < end) {
    const s = await S();
    if (s && pred(s)) return s;
    await sleep(200);
  }
  log(`timeout waiting for ${label}`);
  return null;
}
async function ticks(seconds) {
  const now = (await S()).game_time_s;
  await page.waitForFunction(target => window.__starlit.game_time_s >= target, now + seconds, { timeout: 60000 });
}
async function key(k) {
  await page.keyboard.down(k);
  await ticks(0.25);
  await page.keyboard.up(k);
}
const held = new Set();
async function setKeys(want) {
  for (const k of [...held]) if (!want.has(k)) { await page.keyboard.up(k); held.delete(k); }
  for (const k of want) if (!held.has(k)) { await page.keyboard.down(k); held.add(k); }
}
// Same pulsed WASD walker as web_playthrough_1b.mjs / 2a.
async function walk(points, label, timeoutMs = 900000) {
  const end = Date.now() + timeoutMs;
  for (const [x, z] of points) {
    let stuck = 0, last = null;
    while (Date.now() < end) {
      const s = await S();
      const dx = x - s.pos[0], dz = z - s.pos[2];
      const dist = Math.hypot(dx, dz);
      if (dist < 0.45) break;
      const want = new Set();
      const ax = Math.abs(dx) / dist, az = Math.abs(dz) / dist;
      if (ax > 0.38) want.add(dx > 0 ? 'KeyD' : 'KeyA');
      if (az > 0.38) want.add(dz > 0 ? 'KeyS' : 'KeyW');
      const [px, py] = s.screen;
      await page.mouse.move(px + (dx / dist) * 140, py + (dz / dist) * 100);
      await setKeys(want);
      await sleep(Math.min(1500, Math.max(70, dist * 190)));
      await setKeys(new Set());
      if (last && Math.hypot(s.pos[0] - last[0], s.pos[2] - last[1]) < 0.01) stuck++; else stuck = 0;
      last = [s.pos[0], s.pos[2]];
      if (stuck > 30) { log(`stuck near ${s.pos} -> ${x},${z} (${label})`); break; }
    }
  }
  await setKeys(new Set());
  await sleep(300);
  const s = await S();
  const [x, z] = points[points.length - 1];
  const ok = Math.hypot(x - s.pos[0], z - s.pos[2]) < 0.8;
  if (!ok) log(`walk ${label} ended at ${s.pos}`);
  return ok;
}
async function aim(name) {
  const s = await S();
  const p = s.points_screen[name];
  if (p) await page.mouse.move(p[0], p[1]);
  await ticks(0.4);
}
async function shot(name) { await page.screenshot({ path: `${outDir}/${name}.png` }); log(`screenshot ${name}`); }
const count = (list, id) => (list ?? []).filter((s) => s.item_id === id).reduce((a, s) => a + s.count, 0);

async function saveAndReload(label) {
  const before = await S();
  await page.keyboard.down('KeyK');
  await page.waitForFunction(() => window.__starlit?.toast === 'Game saved', null, { timeout: 120000 });
  await page.reload();
  await page.keyboard.up('KeyK');
  await boot();
  const after = await S();
  log(`reload ${label}: pos ${after.pos} route ${JSON.stringify(after.route)} bag ${JSON.stringify(after.bag)} toast ${after.toast}`);
  return { before, after };
}

const SHIP_OUT = [[0.3, 14.2], [0, 12.6], [0, 10.2]];
const HOME = [[-7.0, 10.2], [0, 10.2], [0, 12.6], [0.3, 14.2]];
const GLADE_IN = [-7.0, 10.2];
const FRUIT = [-8.6, 10.7];
const EAST_BANK = [-10.6, 9.0];
const IN_RIVER = [-12.2, 9.0];
const WEST_BANK = [-14.4, 9.0];
const SPRING = [-14.9, 10.3];
const LADDER_FOOT = [-15.6, 6.3];
const DECK = [-18.0, 6.6];
const LADDER_TOP = [-17.3, 6.3];

async function useKey(target, k) {
  await aim(target);
  await key(k);
  await ticks(0.5);
  return S();
}

await page.goto(url);
await boot();
let s = await S();
check(!!s?.route && s.route.traverse === 'walk' && !s.route.started && s.route.water_on, 'new game: route ready, river registered', JSON.stringify(s?.route));
check(await walk([...SHIP_OUT, GLADE_IN, FRUIT], 'to fruit'), 'walked from the ship into the river glade');
check((await S()).objective.includes('Pick a forest fruit'), 'HUD: Pick a forest fruit');
s = await useKey('route_fruit_a', 'KeyE');
check(count(s.bag, 'fruit_forest') === 1 && s.route.started && s.route.hud.includes('Food'), 'E picks a forest fruit; HUD shows food/water', s.route.hud);
s = await useKey('route_fruit_a', 'KeyE');
check(count(s.bag, 'fruit_forest') === 1, 'E again: nothing more');
check((await S()).objective.includes('Swim west to the spring'), 'HUD: Swim west to the spring');
await shot('route_web_01_fruit');
check(await walk([EAST_BANK, IN_RIVER], 'into river'), 'stepped into the river');
s = await S();
check(s.route.traverse === 'swim' && Math.abs(s.pos[1] - 0.035) < 0.1, 'swimming at the surface', JSON.stringify(s.pos));
await shot('route_web_02_swimming');
check(await walk([WEST_BANK], 'west bank'), 'swam across to the west bank');
await ticks(0.3);
s = await S();
check(s.route.traverse === 'walk' && Math.abs(s.pos[1]) < 0.08, 'out on the west bank, walking', JSON.stringify(s.pos));
// Shift dash (holding S) and a right-click order both work again on the bank.
let a = s.pos;
// Dash north along the open bank (x -16.5..-13.5, z 4.5..12.5).
await page.keyboard.down('KeyW');
await page.keyboard.down('ShiftLeft');
await ticks(0.15);
await page.keyboard.up('ShiftLeft');
await page.keyboard.up('KeyW');
s = await S();
check(Math.hypot(s.pos[0] - a[0], s.pos[2] - a[2]) > 1.2, 'Shift dash works on the bank', `${a} -> ${s.pos}`);
// Back to the middle of the bank, then right-click ~2.5 m south of the
// explorer (screen y grows southward) on open bank.
await walk([[-14.6, 8.6]], 'mid bank');
s = await S();
a = s.pos;
await page.mouse.click(s.screen[0], s.screen[1] + 95, { button: 'right' });
await ticks(2.0);
s = await S();
check(Math.hypot(s.pos[0] - a[0], s.pos[2] - a[2]) > 0.8 && s.pos[2] > a[2], 'right-click order works on the bank', `${a} -> ${s.pos}`);
check(await walk([SPRING], 'spring'), 'to the spring');
check((await S()).objective.includes('Collect clean water'), 'HUD: Collect clean water');
s = await useKey('route_spring', 'KeyE');
check(count(s.bag, 'water_clean') === 1 && s.route.gathered.includes('route_spring'), 'E fills a flask of clean water');
check((await S()).objective.includes('Climb to the lookout'), 'HUD: Climb to the lookout');
check(await walk([[-14.6, 8.6], LADDER_FOOT], 'ladder foot'), 'to the ladder foot');
await aim('route_ladder_foot');
const foot = await S();
await page.keyboard.down('KeyE');
await page.waitForFunction(() => window.__starlit.route.traverse === 'climb');
await page.keyboard.up('KeyE');
const midClimb = await saveAndReload('mid-climb');
check(midClimb.before.route.traverse === 'climb' && midClimb.after.route.traverse === 'walk'
  && Math.hypot(...midClimb.after.pos.map((v, i) => v - foot.pos[i])) < 0.25,
  'K during climb reloads at the last safe foot position');
check(JSON.stringify(midClimb.after.bag) === JSON.stringify(foot.bag)
  && JSON.stringify(midClimb.after.route.gathered) === JSON.stringify(foot.route.gathered)
  && midClimb.after.objective.includes('Climb to the lookout'), 'mid-climb reload preserves supplies, sources and objective');
s = await useKey('route_ladder_foot', 'KeyE');
check(s.route.traverse === 'climb' || s.pos[1] > 0.3, 'E starts the climb', JSON.stringify({ t: s.route.traverse, pos: s.pos }));
s = await waitFor((s) => s.route.traverse === 'walk' && s.pos[1] > 2.3, 20000, 'climb up');
check(!!s, 'reached the lookout deck', JSON.stringify(s?.pos));
check(await walk([DECK], 'deck'), 'walked to the lookout camp');
check((await S()).objective.includes('Craft a trail ration'), 'HUD: Craft a trail ration');
s = await useKey('route_camp', 'KeyC');
check(count(s.bag, 'trail_ration') === 1 && count(s.bag, 'fruit_forest') === 0 && count(s.bag, 'water_clean') === 0, 'C crafts a trail ration (fruit + water used)', JSON.stringify(s.bag));
s = await useKey('route_camp', 'KeyC');
check(count(s.bag, 'trail_ration') === 1, 'C again: nothing (no inputs)');
check((await S()).objective.includes('Survey: Walk north'), 'HUD: supplied on the deck -> survey ridge (Lookout survey)', (await S()).objective);
const food0 = s.route.hunger, water0 = s.route.thirst;
await key('KeyR');
await ticks(0.4);
s = await S();
check(count(s.bag, 'trail_ration') === 0 && s.route.hunger > food0 && s.route.thirst > water0, 'R eats the ration', `food ${food0} -> ${s.route.hunger}, water ${water0} -> ${s.route.thirst}`);
check((await S()).objective.includes('Survey: Walk north'), 'HUD: deck points to the survey ridge (Lookout survey)', (await S()).objective);
await shot('route_web_03_lookout');
let r = await saveAndReload('on the deck');
check(Math.abs(r.after.pos[1] - 2.4) < 0.1 && Math.hypot(r.after.pos[0] - r.before.pos[0], r.after.pos[2] - r.before.pos[2]) < 0.6
  && JSON.stringify(r.after.bag) === JSON.stringify(r.before.bag) && Math.abs(r.after.route.thirst-r.before.route.thirst)<0.5
  && r.after.route.gathered.length === 2 && Math.abs(r.after.route.hunger - r.before.route.hunger) < 0.5,
  'reload right after K on the deck: same spot, gathered points and needs kept', `${r.before.pos} -> ${r.after.pos}`);
check((await S()).objective.includes('Survey: Walk north'), 'HUD: deck points to the survey ridge (Lookout survey)', (await S()).objective);
check(await walk([LADDER_TOP], 'ladder top'), 'to the ladder top');
s = await useKey('route_ladder_top', 'KeyE');
s = await waitFor((s) => s.route.traverse === 'walk' && s.pos[1] < 0.1, 20000, 'climb down');
check(!!s, 'climbed down to the foot', JSON.stringify(s?.pos));
check(await walk([[-14.6, 8.6], WEST_BANK, IN_RIVER], 'back into river'), 'back into the river');
s = await S();
check(s.route.traverse === 'swim', 'swimming again');
r = await saveAndReload('in the river');
check(r.after.route.traverse === 'walk' && Math.abs(r.after.pos[1]) < 0.08 && (r.after.pos[0] < -13.4 || r.after.pos[0] > -11.1),
  'reload right after K in the river: back on a bank (safe spot)', `${r.before.pos} -> ${r.after.pos}`);
check(r.after.route.gathered.length === 2 && count(r.after.bag, 'trail_ration') === 0, 'progress kept after the river reload');
const homeVia = r.after.pos[0] > -12 ? [] : [IN_RIVER, EAST_BANK];
check(await walk([...homeVia, ...HOME], 'home'), 'walked back aboard the ship');
s = await S();
check(s.location === 'ship', 'route done: back on the ship', s.location);
check(s.objective.length > 0 && !s.objective.startsWith('River Glade'), 'main objective restored aboard', s.objective);
await shot('route_web_04_home');
const legacy = JSON.parse(readFileSync(join(here, '../fixtures/saves/save_v3_from_2b.json'), 'utf8'));
legacy.checkpoint_position = [-8.6, 0, 10.7];
legacy.location = 'planet';
legacy.planet_id = 'forest_planet';
legacy.beacon = {id: 'beacon_test', planet_id: legacy.planet_id, position: [-9,0,10], loot:[{item_id:'battery',count:1}]};
await page.evaluate(([k,v]) => localStorage.setItem(k,JSON.stringify(v)), [SAVE_KEY,legacy]);
await page.reload();
await boot();
s = await S();
check(!s.save_locked && s.beacon && Math.abs(s.pos[0]+8.6)<0.3 && s.objective.startsWith('Recover your Beacon'),
  'older SaveV3 in glade: Beacon objective takes priority', s.objective);

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB ROUTE PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
