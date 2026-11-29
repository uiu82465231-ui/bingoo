// Phase 2A Web playthrough with real keyboard/mouse input (Chromium, fresh
// profile): ship -> shortcut (Lumen) -> brood nest -> shoot the Brood Mother
// -> pick up the egg -> [K + reload] -> incubator -> [K + reload while
// hatching] -> claim Emberling -> [K + reload] -> detour -> Ember burn (X)
// -> walk through the burned thorns -> [K + reload].
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_2a.mjs "http://localhost:8000/index.html?noenemy" out_dir
//
// ?noenemy pauses the bug and the Brood Mother's AI so the run is repeatable
// (the boss can still be shot). Needs the `playwright` package.
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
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
// Same pulsed WASD walker as web_playthrough_1b.mjs.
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

// K, wait for the game to confirm, reload the page at once, boot again.
async function saveAndReload(label) {
  const before = await S();
  await page.keyboard.down('KeyK');
  await page.waitForFunction(() => window.__starlit?.toast === 'Game saved', null, { timeout: 120000 });
  await page.reload();
  await page.keyboard.up('KeyK');
  await boot();
  const after = await S();
  log(`reload ${label}: p2 ${JSON.stringify(after.p2)}`);
  return { before, after };
}

const SHIP_OUT = [[0.3, 14.2], [0, 12.6], [0, 9.5]];
const HOME = [[0, 9.5], [0, 12.6], [0, 14.0]];
const PAD = [1.9, 15.65];
const INCUBATOR = [0.3, 16.1];
const STATION = [-2.1, 14.7];
const NEST = [[-3, -8.6], [-6.5, -9.0], [-9.5, -7.6]];

await page.goto(url);
await boot();
let s = await S();
check(!!s?.p2 && s.p2.nest.boss_alive && s.p2.ember === '' && s.p2.difficulty === 'standard', 'Phase 2A boots: nest live, no Emberling, Standard', JSON.stringify(s?.p2?.nest));

// Lumen on Follow to open the shortcut.
await walk([PAD], 'to pad');
await aim('pet_pad');
await key('KeyE');
check(!!(await waitFor((s) => s.pet === 'following', 8000, 'follow')), 'Lumen follows (for the shortcut)');
await walk([...SHIP_OUT, [-3, 5], [-6.5, 3], [-6.5, 0.1]], 'to gate');
check(!!(await waitFor((s) => s.shortcut_open, 30000, 'gate')), "Lumen's light opens the shortcut");
check(await walk([[-6.5, -4], ...NEST], 'to nest'), 'walked into the brood nest clearing');
s = await S();
check(s.p2.boss_hp === 14, 'Brood Mother waits at the nest (14 HP)', JSON.stringify({ hp: s.p2.boss_hp, state: s.p2.boss_state }));
await shot('web2a_01_nest_boss');

// Shoot it with the mouse (hold left button; fire rate 0.24 s).
s = await S();
await page.mouse.move(s.p2.boss_screen[0], s.p2.boss_screen[1]);
await page.mouse.down();
s = await waitFor((s) => !s.p2.nest.boss_alive, 240000, 'boss down');
await page.mouse.up();
check(!!s && s.p2.drop === 'egg_ember' && s.p2.nest.eggs_dropped === 1, 'mouse fire defeats the Brood Mother; it drops the Ember egg', JSON.stringify(s?.p2?.nest));
await sleep(500);
await shot('web2a_02_boss_defeated_egg');

const drop = (await S()).points.nest_drop;
await walk([[drop[0], drop[2] + 1.0]], 'to egg');
await aim('nest_drop');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'egg_ember') === 1 && s.p2.drop === '', 8000, 'pickup');
check(!!s, 'E picks up the egg');
await key('KeyE');
s = await S();
check(count(s.bag, 'egg_ember') === 1, 'pressing E again adds nothing');

let r = await saveAndReload('after pickup');
check(count(r.after.bag, 'egg_ember') === 1 && r.after.p2.drop === '' && !r.after.p2.nest.boss_alive,
  'reload right after K (field): one egg in the bag, boss stays defeated', JSON.stringify({ bag: r.after.bag, nest: r.after.p2.nest }));

// Home through the open shortcut; Lumen to Work; egg into the incubator.
await walk([[-6.5, -9.0], [-3, -8.6], [-6.5, -4], [-6.5, 3], [-3, 5], ...HOME], 'home', 900000);
await walk([PAD], 'to pad 2');
await aim('pet_pad');
await key('KeyE');
check(!!(await waitFor((s) => s.pet === 'working', 8000, 'work')), 'Lumen to Work (frees the companion slot)');
await walk([INCUBATOR], 'to incubator');
await aim('incubator');
await key('KeyE');
s = await waitFor((s) => s.p2.incubator === 'hatching', 8000, 'hatching');
check(!!s && count(s.bag, 'egg_ember') === 0, 'E places the egg: hatching', JSON.stringify({ ms: s?.p2?.incubator_ms }));
await shot('web2a_03_incubator_hatching');
await ticks(3);
r = await saveAndReload('while hatching');
check(r.after.p2.incubator === 'hatching' && r.after.p2.incubator_ms <= r.before.p2.incubator_ms + 300
  && r.after.p2.incubator_ms > 0 && count(r.after.bag, 'egg_ember') === 0,
  'reload right after K while hatching: same egg, time left kept', `${r.before.p2.incubator_ms} -> ${r.after.p2.incubator_ms}`);

s = await waitFor((s) => s.p2.incubator === 'ready', 900000, 'hatch');
check(!!s, 'egg hatches on gameplay time');
await walk([INCUBATOR], 'to incubator 2');
await aim('incubator');
await key('KeyE');
s = await waitFor((s) => s.p2.ember === 'ship', 8000, 'claim');
check(!!s && s.p2.hatched_total === 1 && s.p2.ember_level === 1, 'E claims the hatchling: Emberling Lv1 on the ship');
await shot('web2a_04_emberling_hatched');
await key('KeyE');
s = await waitFor((s) => s.p2.ember === 'following', 8000, 'ember follow');
check(!!s && s.p2.hatched_total === 1, 'E again: Emberling follows (no second claim)');
r = await saveAndReload('after claim');
check(r.after.p2.ember === 'following' && r.after.p2.hatched_total === 1 && r.after.p2.incubator === 'empty' && r.after.pet === 'working',
  'reload right after K: one Emberling following, Lumen still working', JSON.stringify(r.after.p2));

// Lumen keeps working while Emberling follows: empty the station first, then
// check production continued while we were out with Emberling.
await walk([STATION], 'to station');
await aim('battery_station');
s = await S();
if (s.station.stored > 0) {
  await key('KeyE');
  await waitFor((s) => s.station.stored === 0, 8000, 'take cells');
}
const st0 = await S();
check(st0.pet === 'working' && st0.station.running && st0.station.stored === 0 && st0.p2.ember === 'following',
  'Lumen WORK + Emberling FOLLOW together; station emptied before leaving', JSON.stringify({ station: st0.station, ember: st0.p2.ember }));

// Detour: Ember burn on the first thorn patch, then walk through it unlit.
s = await S();
if (s.flashlight.on) await key('KeyF');
await walk([...SHIP_OUT, [4, 4.8], [15.5, 4.8], [17.7, 4.4]], 'to thorns', 900000);
await ticks(1.5);
await key('KeyX');
s = await waitFor((s) => s.p2.cleared_thorns.includes('ThornsSouth'), 8000, 'burn');
check(!!s && s.p2.ember_xp === 10, 'X: Ember burn clears ThornsSouth (+10 XP)', JSON.stringify(s?.p2?.cleared_thorns));
const away = (s?.game_time_s ?? 0) - st0.game_time_s;
check(!!s && s.pet === 'working' && s.station.running && s.p2.ember === 'following'
  && (s.station.stored > 0 || s.station.time_left_ms < st0.station.time_left_ms - 1000),
  'while Emberling burned thorns, Lumen kept the station producing',
  `${away.toFixed(1)} s away: stored ${st0.station.stored} -> ${s?.station.stored}, next cell ${st0.station.time_left_ms} -> ${s?.station.time_left_ms} ms`);
await sleep(200);
await shot('web2a_05_ember_burn');
const hp = (await S()).hp;
await walk([[17.7, 2.6], [17.7, 0.2], [17.7, -0.9]], 'through burned thorns');
s = await S();
check(s.hp === hp, 'walked through the burned patch in the dark without damage', `${hp} -> ${s.hp}`);
r = await saveAndReload('after burn');
check(r.after.p2.cleared_thorns.includes('ThornsSouth') && r.after.p2.ember_xp === 10 && r.after.p2.ember === 'following',
  'reload right after K: thorns stay burned, XP kept', JSON.stringify(r.after.p2));
await shot('web2a_06_after_reload_burned');

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB 2A PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
