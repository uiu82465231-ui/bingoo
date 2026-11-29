// Phase 2B Web playthrough with real keyboard/mouse input (Chromium, fresh
// profile). Starts from the real SaveV2 written by the 2A build
// (tests/fixtures/saves/save_v2_from_2a.json: Emberling hatched and following,
// Lumen on Work), put into the browser save slot before the game boots:
//   cockpit Star Map (atmosphere rule shown) -> fly to the Spore moon ->
//   Emberling waits aboard, land alone -> mine spore crystals -> [K + reload
//   on the moon] -> back aboard: craft + fit the rebreather (pet pad, C) ->
//   Emberling out on the moon -> [K + reload] -> fly home -> [K + reload].
// Lumen's station is checked to keep producing while you are away.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_2b.mjs "http://localhost:8000/index.html?noenemy" out_dir
//
// Needs the `playwright` package.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const here = dirname(fileURLToPath(import.meta.url));
const V2_FIXTURE = readFileSync(join(here, '../fixtures/saves/save_v2_from_2a.json'), 'utf8');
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
  log(`reload ${label}: planet ${after.p2b.planet} pos ${after.pos} p2b ${JSON.stringify(after.p2b)} ember ${after.p2.ember}`);
  return { before, after };
}

const SHIP_OUT = [[0.3, 14.2], [0, 12.6], [0, 9.5]];
const HOME = [[0, 9.5], [0, 12.6], [0, 14.0]];
const PAD = [1.9, 15.65];
const INCUBATOR = [0.3, 16.1];
const COCKPIT = [-1.85, 15.6];
const RIDGE = [2.0, 0.0];          // inside the forest ridge at home; open floor on the moon
const SPORE_A = [-7.5, -0.8];      // 1.2 m south of the spore_a crystal

// Fresh profile: boot once, put the 2A build's SaveV2 in the save slot, boot again.
await page.goto(url);
await boot();
await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, V2_FIXTURE]);
await page.reload();
await boot();
let s = await S();
check(!!s?.p2b && s.p2b.planet === 'forest_planet' && s.p2.ember === 'following' && s.pet === 'working' && s.p2.cleared_thorns.includes('ThornsSouth'),
  'the 2A save (SaveV2) opens: home, Emberling following, Lumen working', JSON.stringify({ planet: s?.p2b?.planet, ember: s?.p2?.ember, pet: s?.pet }));
const home0 = { thorns: s.p2.cleared_thorns, trips: s.trips.length, locker: s.locker, nest: s.p2.nest };

// Star Map at the cockpit console.
await walk([COCKPIT], 'to cockpit');
await aim('star_map');
await key('KeyE');
s = await waitFor((s) => s.p2b.map_open, 8000, 'map open');
check(!!s && s.p2b.map_selected === 'spore_moon', 'E at the console opens the Star Map (Spore moon selected)');
const txt = s?.p2b?.map_text ?? '';
check(txt.includes('Emberling cannot breathe spore haze without a Spore rebreather: it waits aboard') && txt.includes('explore alone')
  && txt.includes('Lumen (WORK) stays on the ship'), 'Star Map shows the atmosphere rule before flying', txt.replace(/\n/g, ' | '));
await shot('web2b_01_star_map');
await key('KeyE');
s = await waitFor((s) => s.p2b.planet === 'spore_moon' && !s.p2b.map_open, 8000, 'travel');
check(!!s && s.p2b.zone === 'spore_moon' && s.p2b.moon_visible && s.p2.ember === 'ship' && s.pet === 'working',
  'E flies to the Spore moon: Emberling waits aboard, Lumen still on Work', JSON.stringify({ ember: s?.p2?.ember, pet: s?.pet, toast: s?.toast }));
await ticks(1);
await shot('web2b_02_landed_moon');
const st0 = await S();

// Land alone, cross where the forest ridge stands at home, mine spore crystals.
check(await walk([...SHIP_OUT, [1, 5], RIDGE], 'to ridge spot'), 'walked out alone across open moon floor');
s = await S();
check(Math.abs(s.pos[1]) < 0.15 && s.location === 'planet' && s.trip.active === false, 'on the ground where the forest ridge would be; no forest trip',
  JSON.stringify({ pos: s.pos, trip: s.trip.active }));
check(s.p2.ember === 'ship', 'Emberling stayed aboard');
check(await walk([[-4, -0.6], SPORE_A], 'to spore crystal'), 'reached the spore crystals');
await aim('spore_a');
await key('KeyE');
await ticks(1.0);
await aim('spore_a');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'ore_spore') === 2, 15000, 'mine');
check(!!s, 'E mines two spore crystals', JSON.stringify(s?.bag));
await shot('web2b_03_mining_spores');
let r = await saveAndReload('on the moon');
check(r.after.p2b.planet === 'spore_moon' && r.after.p2b.moon_visible && Math.hypot(r.after.pos[0] - r.before.pos[0], r.after.pos[2] - r.before.pos[2]) < 0.6
  && count(r.after.bag, 'ore_spore') === 2 && r.after.p2.ember === 'ship' && r.after.pet === 'working',
  'reload right after K on the moon: same planet, spot, bag; Emberling aboard', `${r.before.pos} -> ${r.after.pos}`);
check(JSON.stringify(r.after.p2.cleared_thorns) === JSON.stringify(home0.thorns) && r.after.trips.length === home0.trips
  && JSON.stringify(r.after.locker) === JSON.stringify(home0.locker), 'home progress intact in the moon save');

// Back aboard: Lumen kept working; craft + fit the rebreather at the pet pad.
check(await walk([[-4, -0.6], [-1, 6], ...HOME], 'home'), 'walked back aboard');
s = await S();
check(s.pet === 'working' && s.station.running && (s.station.stored > st0.station.stored || s.station.time_left_ms !== st0.station.time_left_ms),
  'Lumen kept the station producing while you explored', `${(s.game_time_s - st0.game_time_s).toFixed(1)} s: stored ${st0.station.stored} -> ${s.station.stored}, next ${st0.station.time_left_ms} -> ${s.station.time_left_ms} ms`);
await walk([PAD], 'to pad');
await aim('pet_pad');
await key('KeyC');
s = await waitFor((s) => s.p2b.gear_items === 1, 8000, 'craft');
check(!!s && count(s.bag, 'ore_spore') === 0 && count(s.bag, 'battery') === 2, 'C at the pet pad crafts the Spore rebreather (2 spore + 1 cell)');
await key('KeyC');
s = await waitFor((s) => s.p2b.ember_gear === 'spore_rebreather', 8000, 'fit');
check(!!s && s.p2b.gear_items === 0, 'C again fits it on Emberling');
await walk([INCUBATOR], 'to incubator');
await aim('incubator');
await key('KeyE');
s = await waitFor((s) => s.p2.ember === 'following', 8000, 'ember follow');
check(!!s, 'Emberling can follow on the Spore moon now');
await shot('web2b_04_rebreather_fitted');
await walk([...SHIP_OUT, [-1, 6]], 'out with Emberling');
await ticks(2);
s = await S();
const d = s.p2.ember_pos ? Math.hypot(s.p2.ember_pos[0] - s.pos[0], s.p2.ember_pos[2] - s.pos[2]) : 99;
check(s.location === 'planet' && s.p2.ember === 'following' && d < 3.0, 'Emberling walks out on the Spore moon with you', `distance ${d.toFixed(2)}`);
await shot('web2b_05_emberling_on_moon');
r = await saveAndReload('with Emberling out');
check(r.after.p2b.planet === 'spore_moon' && r.after.p2.ember === 'following' && r.after.p2b.ember_gear === 'spore_rebreather' && r.after.p2b.gear_items === 0,
  'reload right after K: Emberling out with its rebreather, no spare duplicated');

// Fly home.
await walk([[0, 9.5], ...HOME, COCKPIT], 'to cockpit 2');
await aim('star_map');
await key('KeyE');
s = await waitFor((s) => s.p2b.map_open, 8000, 'map 2');
check(!!s && s.p2b.map_selected === 'forest_planet' && s.p2b.map_text.includes('Emberling breathes forest air'), 'Star Map: home selected');
await key('KeyE');
s = await waitFor((s) => s.p2b.planet === 'forest_planet' && !s.p2b.map_open, 8000, 'home');
check(!!s && !s.p2b.moon_visible && s.p2.ember === 'following' && s.pet === 'working', 'flew home: forest back, Emberling following, Lumen working');
check(JSON.stringify(s.p2.cleared_thorns) === JSON.stringify(home0.thorns) && s.trips.length === home0.trips && JSON.stringify(s.p2.nest) === JSON.stringify(home0.nest),
  'home progress as left (thorns, trips, nest)');
await ticks(1);
await shot('web2b_06_home_again');
r = await saveAndReload('at home');
check(r.after.p2b.planet === 'forest_planet' && r.after.p2b.visited.includes('spore_moon') && r.after.p2b.travels === 2
  && r.after.p2b.ember_gear === 'spore_rebreather' && r.after.p2.ember === 'following',
  'reload right after K at home: planet, travel history and gear kept', JSON.stringify(r.after.p2b));

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB 2B PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
