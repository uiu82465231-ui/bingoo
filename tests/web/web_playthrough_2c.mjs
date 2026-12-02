// Phase 2C camp Web playthrough with real keyboard/mouse input (Chromium).
// Route A (fresh profile, new game): mine 3 cyan, repair the generator (E),
//   walk the shortcut, claim 2 cells (E) once, trade 1 cyan for 1 cell (C),
//   fly to the Spore moon and back, no second reward, K + reload.
// Route B (second fresh profile/origin): put the real SaveV3 written by the
//   2B build (no camp record) in the save slot -> camp NEUTRAL, player and
//   pets intact; repair, raid the cache (3 cells, HOSTILE, shortcut stays
//   open), no second raid / reward / trade, K + reload.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8005 &
//   python3 -m http.server --directory build/web 8006 &
//   node tests/web/web_playthrough_2c.mjs A "http://localhost:8005/index.html?noenemy" out_dir
//   node tests/web/web_playthrough_2c.mjs B "http://localhost:8006/index.html?noenemy" out_dir
//
// Each route needs its own origin (separate browser save). Needs `playwright`.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const route = process.argv[2] ?? 'A';
const url = process.argv[3] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[4] ?? '.';
const here = dirname(fileURLToPath(import.meta.url));
const V3_FIXTURE = readFileSync(join(here, '../fixtures/saves/save_v3_from_2b.json'), 'utf8');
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
  log(`reload ${label}: planet ${after.p2b.planet} pos ${after.pos} camp ${JSON.stringify(after.camp)} bag ${JSON.stringify(after.bag)}`);
  return { before, after };
}

const SHIP_OUT = [[0.3, 14.2], [0, 12.6], [0, 9.5]];
const HOME = [[0, 9.5], [0, 12.6], [0, 14.0]];
const COCKPIT = [-1.85, 15.6];
const GEN = [11.0, 8.85];       // north of the generator box, facing it
const TRADER = [14.0, 9.85];
const CACHE = [17.0, 8.85];
const CAMP_IN = [9.6, 9.2];     // west opening of the camp yard
// Keep clear of the cyan_landing_b ore collider at (6.4, 9.0).
const AROUND_ORE_EAST = [[3.5, 10.6], [8.5, 10.6]];
const AROUND_ORE_WEST = [[8.5, 10.6], [3.5, 10.6]];
const camp = (s) => s.camp;

// Press a key at a camp station. Returns the state plus every toast seen
// meanwhile (another toast, e.g. the battery station, can replace it fast).
async function use(point, target, k = 'KeyE') {
  // Coming from the west yard entrance: go round the generator box
  // (x 10.55..11.45, z 9.55..10.45) instead of walking into it.
  const here = (await S()).pos;
  const via = here[0] < 11.8 && point[0] > 12 ? [[12.2, 8.4]] : [];
  await walk([...via, point], `to ${target}`);
  await aim(target);
  const seen = new Set();
  await page.keyboard.down(k);
  const end = Date.now() + 8000;
  const t1 = (await S()).game_time_s + 0.85;
  let s;
  while (Date.now() < end) {
    s = await S();
    if (s.toast) seen.add(s.toast);
    if (s.game_time_s >= t1) break;
    await sleep(60);
  }
  await page.keyboard.up(k);
  s.toast = [...seen].join(' | ');
  return s;
}
async function fly() {
  await walk([COCKPIT], 'to cockpit');
  await aim('star_map');
  await key('KeyE');
  await waitFor((s) => s.p2b.map_open, 8000, 'map');
  const from = (await S()).p2b.planet;
  await key('KeyE');
  return waitFor((s) => s.p2b.planet !== from && !s.p2b.map_open, 8000, 'travel');
}
// Mine `times` ore from a node: press E again (max 3 tries per ore) until
// the bag count really goes up, so a swing lost to CPU load is retried.
async function mine(id, stand, times, startAt = null) {
  // startAt: walk there instead (QA of the step-back below: OFFSTAND=1).
  await walk([startAt ?? stand], `to ${id}`);
  for (let i = 0; i < times; i++) {
    const before = (await S()).bag.reduce((a, s) => a + s.count, 0);
    for (let tries = 0; tries < 3; tries++) {
      await aim(id);
      let at = await S();
      // At ~1 FPS the explorer can coast past the 0.45 m walk stop and end
      // just outside the 1.8 m mining range (no prompt): step back in first.
      if (!at.prompt.includes('Mine')) {
        log(`mine ${id}: no mine prompt at ${at.pos.map((v) => v.toFixed(2))} (prompt "${at.prompt}"), stepping back to ${stand}`);
        await walk([stand], `back to ${id}`);
        await aim(id);
        at = await S();
      }
      log(`mine ${id}: at ${at.pos.map((v) => v.toFixed(2))} prompt "${at.prompt}"`);
      await key('KeyE');
      await ticks(1.0);
      const now = (await S()).bag.reduce((a, s) => a + s.count, 0);
      if (now > before) break;
      log(`mine ${id}: retry ${tries + 1}`);
    }
  }
}

await page.goto(url);
await boot();
let s, r;

if (route === 'A') {
  s = await S();
  check(s.camp.standing === 'NEUTRAL' && !s.camp.gate_open && s.p2b.planet === 'forest_planet', 'new game: camp NEUTRAL, gate closed', JSON.stringify(s.camp));
  await walk(SHIP_OUT, 'out');
  // OFFSTAND=1 starts 2.2 m from the ore (outside the 1.8 m range, no
  // prompt) so the log proves mine() steps back in before pressing E.
  await mine('cyan_landing_a', [-5.6, 9.8], 1, process.env.OFFSTAND === '1' ? [-5.6, 10.8] : null);
  await mine('cyan_landing_b', [6.4, 10.4], 2);
  s = await S();
  check(count(s.bag, 'ore_cyan') === 3, 'mined 3 cyan ore', JSON.stringify(s.bag));
  check(await walk([[8.5, 10.0], CAMP_IN], 'into camp'), 'walked into the camp yard from the landing');
  s = await use(GEN, 'camp_generator');
  check(s.camp.standing === 'FRIENDLY' && s.camp.powered && s.camp.gate_open && count(s.bag, 'ore_cyan') === 1,
    'E at the generator: 2 cyan spent, camp FRIENDLY, shortcut open', JSON.stringify({ camp: s.camp, bag: s.bag, toast: s.toast }));
  check((await S()).prompt === 'FRIENDLY camp · Generator running', 'generator prompt now reads "Generator running"', (await S()).prompt);
  await shot('web2c_A1_generator_friendly');
  s = await use(GEN, 'camp_generator');
  check(count(s.bag, 'ore_cyan') === 1 && s.toast.includes('already'), 'E again: no more ore spent', s.toast);
  check(await walk([[14, 8.3], [14, 5.6]], 'through shortcut'), 'walked north through the open shortcut');
  s = await S();
  check(s.pos[2] < 6.2, 'north of the camp gate line (z 7)', JSON.stringify(s.pos));
  await walk([[14, 8.3]], 'back into camp');
  const b0 = count((await S()).bag, 'battery');
  s = await use(TRADER, 'camp_trader');
  check(count(s.bag, 'battery') === b0 + 2 && s.camp.claimed, 'E at the trader: repair reward 2 cells', `${b0} -> ${count(s.bag, 'battery')}`);
  s = await use(TRADER, 'camp_trader');
  check(count(s.bag, 'battery') === b0 + 2, 'E again: reward not paid twice', s.toast);
  s = await use(TRADER, 'camp_trader', 'KeyC');
  check(count(s.bag, 'battery') === b0 + 3 && count(s.bag, 'ore_cyan') === 0, 'C: 1 cyan -> 1 cell', JSON.stringify(s.bag));
  s = await use(TRADER, 'camp_trader', 'KeyC');
  check(count(s.bag, 'battery') === b0 + 3 && count(s.bag, 'ore_cyan') === 0, 'C without cyan: nothing changes', s.toast);
  await shot('web2c_A2_trader');
  const cellsA = count(s.bag, 'battery');
  await walk([[14, 8.3], CAMP_IN, ...AROUND_ORE_WEST, ...HOME], 'home');
  s = await fly();
  check(!!s && s.p2b.planet === 'spore_moon', 'flew to the Spore moon');
  s = await fly();
  check(!!s && s.p2b.planet === 'forest_planet' && s.camp.gate_open && s.camp.claimed && s.camp.standing === 'FRIENDLY',
    'flew home: shortcut still open, camp FRIENDLY, reward still claimed', JSON.stringify(s?.camp));
  await walk([...SHIP_OUT, ...AROUND_ORE_EAST, CAMP_IN], 'back to camp');
  s = await use(TRADER, 'camp_trader');
  check(count(s.bag, 'battery') === cellsA, 'after the round trip the reward cannot be claimed again', `${cellsA} -> ${count(s.bag, 'battery')}`);
  r = await saveAndReload('route A');
  check(r.after.camp.standing === 'FRIENDLY' && r.after.camp.gate_open && r.after.camp.claimed && !r.after.camp.looted
    && count(r.after.bag, 'battery') === cellsA && count(r.after.bag, 'ore_cyan') === 0,
    'reload right after K: camp FRIENDLY, shortcut open, cells and ore as before', JSON.stringify({ camp: r.after.camp, bag: r.after.bag }));
  check(await walk([[14, 8.3], [14, 5.6]], 'shortcut after reload'), 'shortcut walkable after reload');
  await shot('web2c_A3_after_reload');
} else {
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, V3_FIXTURE]);
  await page.reload();
  await boot();
  s = await S();
  check(s.camp.standing === 'NEUTRAL' && !s.camp.powered && !s.camp.claimed && !s.camp.looted && !s.camp.gate_open,
    'SaveV3 from 2B (no camp record) opens with the camp NEUTRAL', JSON.stringify(s.camp));
  check(s.p2.ember === 'following' && s.p2b.ember_gear === 'spore_rebreather' && s.pet === 'working' && s.p2b.travels === 2
    && count(s.bag, 'battery') === 2 && count(s.bag, 'ore_cyan') === 3 && s.p2.cleared_thorns.includes('ThornsSouth'),
    'player, Emberling (rebreather) and Lumen data intact', JSON.stringify({ ember: s.p2.ember, gear: s.p2b.ember_gear, pet: s.pet, bag: s.bag }));
  await walk([...SHIP_OUT, ...AROUND_ORE_EAST, CAMP_IN], 'to camp');
  s = await use(GEN, 'camp_generator');
  check(s.camp.powered && s.camp.gate_open && count(s.bag, 'ore_cyan') === 1, 'repaired first (2 cyan): shortcut open');
  const c0 = count(s.bag, 'battery');
  s = await use(CACHE, 'camp_cache');
  check(count(s.bag, 'battery') === c0 + 3 && s.camp.looted && s.camp.standing === 'HOSTILE', 'E at the cache: 3 cells, camp HOSTILE',
    `${c0} -> ${count(s.bag, 'battery')} ${JSON.stringify(s.camp)}`);
  check(s.camp.gate_open && s.camp.powered, 'repaired before the raid: shortcut stays open (current rule)');
  check((await S()).prompt === 'HOSTILE camp · Cache empty', 'cache prompt now reads "Cache empty"', (await S()).prompt);
  await shot('web2c_B1_raided_hostile');
  const cellsB = count(s.bag, 'battery');
  s = await use(CACHE, 'camp_cache');
  check(count(s.bag, 'battery') === cellsB, 'E again: cache empty', s.toast);
  r = await saveAndReload('route B');
  s = r.after;
  check(s.camp.standing === 'HOSTILE' && s.camp.looted && s.camp.gate_open && count(s.bag, 'battery') === cellsB && count(s.bag, 'ore_cyan') === 1,
    'reload right after K: still HOSTILE, same cells, shortcut open', JSON.stringify({ camp: s.camp, bag: s.bag }));
  s = await use(CACHE, 'camp_cache');
  check(count(s.bag, 'battery') === cellsB, 'after reload: cache cannot be raided again', s.toast);
  s = await use(TRADER, 'camp_trader');
  check(count(s.bag, 'battery') === cellsB && !s.camp.claimed && s.toast.includes('hostile: no repairs'), 'after reload: no repair reward from a hostile camp', s.toast);
  s = await use(TRADER, 'camp_trader', 'KeyC');
  check(count(s.bag, 'battery') === cellsB && count(s.bag, 'ore_cyan') === 1 && s.toast.includes('hostile: no repairs'), 'after reload: hostile camp will not trade (cyan kept)', s.toast);
  check(s.p2.ember === 'following' && s.p2b.ember_gear === 'spore_rebreather', 'Emberling still following with its rebreather');
  await shot('web2c_B2_after_reload');
}

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB 2C ${route} PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
