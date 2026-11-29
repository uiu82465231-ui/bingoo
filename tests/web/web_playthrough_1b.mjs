// Phase 1B Web playthrough with real keyboard/mouse input (Chromium).
// Plays trip A (Follow + shortcut) and trip B (Work + detour), saves, reloads
// the page on the same origin, then dies on purpose to test Beacon and Pod.
// Reads window.__starlit (Web builds only) to steer and to check results.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_1b.mjs "http://localhost:8000/index.html?noenemy" out_dir
//
// Needs the `playwright` package and a Chromium build (npm i playwright).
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
    await sleep(150);
  }
  log(`timeout waiting for ${label}`);
  return null;
}
async function ticks(seconds) {
  const now = (await S()).game_time_s;
  await page.waitForFunction(target => window.__starlit.game_time_s >= target, now + seconds,
    { timeout: 30000 });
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
// Walk through waypoints [x, z] with WASD (camera yaw 0: D=+x, S=+z).
// Keys are held in pulses sized to the remaining distance, then released
// before the next read, so slow software-rendered frames cannot overshoot.
async function walk(points, label, timeoutMs = 600000) {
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

async function saveAndReload(label, expectedTrips, checkpoint) {
  // Depositing already autosaves at the locker. Move before K so restoring
  // that autosave instead of this manual snapshot cannot pass the check.
  check(await walk([checkpoint], 'manual save ' + label), 'reached checkpoint for save ' + label);
  const before = await S();
  await page.keyboard.down('KeyK');
  await page.waitForFunction(() => window.__starlit?.toast === 'Game saved');
  await page.reload();
  await page.keyboard.up('KeyK');
  await boot();
  const after = await S();
  check(after.trips.length === expectedTrips
    && JSON.stringify(after.trips) === JSON.stringify(before.trips)
    && JSON.stringify(after.locker) === JSON.stringify(before.locker)
    && Math.hypot(after.pos[0] - before.pos[0], after.pos[2] - before.pos[2]) < 0.2
    && after.pet === before.pet && after.location === 'ship' && !after.roof_visible,
    `reload after confirmed save ${label} restores checkpoint, trips, locker, Lumen and roof`,
    JSON.stringify({ position: after.pos, trips: after.trips.length, locker: after.locker, pet: after.pet }));
  return { before, after };
}

const SHIP_OUT = [[0.3, 14.2], [0, 12.6], [0, 9.5]];
const PAD = [1.9, 15.65];
const LOCKER = [1.8, 14.6];
// Enter through the 2.5 m door (x -1.25..1.25 at z 13.15) before turning to a station.
const STATION = [-2.1, 14.7];

await page.goto(url);
await boot();
let s = await S();
check(s !== null && s.location === 'ship' && s.roof_visible === false, 'boot in the ship, roof hidden', JSON.stringify({ loc: s?.location, roof: s?.roof_visible }));
check(s.enemy_ai === false, '?noenemy pauses the bug for a deterministic run');
await shot('web1b_01_boot_in_ship');

// ---------------- Trip A: Follow + shortcut ----------------
await walk([PAD], 'to pad');
await aim('pet_pad');
await key('KeyE');
s = await waitFor((s) => s.pet === 'following', 5000, 'follow');
check(!!s, 'E at the pet pad sets Lumen to FOLLOW');
await walk(SHIP_OUT, 'leave ship');
s = await S();
check(s.location === 'planet' && s.roof_visible === true && s.trip.active && s.trip.role === 'follow', 'outside: roof shown, trip A started (follow)', JSON.stringify(s.trip));
await shot('web1b_02_outside_roof_shown_follow');
await walk([[-3, 5], [-6.5, 3], [-6.5, 0.1]], 'to gate');
s = await waitFor((s) => s.shortcut_open, 15000, 'gate open');
check(!!s, "Lumen's light opens the shortcut gate");
await sleep(600);
await shot('web1b_03_shortcut_opened_by_lumen');
check(await walk([[-6.5, -4], [-3, -8.6], [-1.6, -9.0]], 'shortcut to clearing'), 'walked through the shortcut');
await aim('violet_field_a');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'ore_violet') >= 1, 10000, 'violet A');
check(!!s, 'mined violet ore (trip A)');
await walk([[-3, -8.6], [-6.5, -4], [-6.5, 3], [-3, 5], [0, 9.5], [0, 12.6], [0, 14.0], LOCKER], 'home A', 900000);
await aim('cargo_locker');
await key('KeyE');
s = await waitFor((s) => s.trips.length >= 1, 5000, 'trip A');
check(!!s && s.trips[0].role === 'follow' && s.trips[0].routes.includes('shortcut'), 'trip A complete: FOLLOW via shortcut', JSON.stringify(s?.trips[0]));
const tripA = s?.trips[0];
await sleep(300);
await shot('web1b_04_trip_A_complete');

await saveAndReload('A', 1, [0, 15]);

// ---------------- Trip B: Work + detour ----------------
await walk([PAD], 'to pad B');
await aim('pet_pad');
await key('KeyE');
s = await waitFor((s) => s.pet === 'working', 5000, 'work');
check(!!s && s.shortcut_open === false, 'E sets Lumen to WORK; shortcut re-sealed');
await walk([STATION], 'to station');
s = await waitFor((s) => s.station.stored >= 1, 300000, 'first cell');
check(!!s, 'station made a cell while Lumen works', JSON.stringify(s?.station));
// The detour is long: wait for a second cell like a player planning ahead.
s = await waitFor((s) => s.station.stored >= 2, 400000, 'second cell');
check(!!s, 'second cell after 18 s more', JSON.stringify(s?.station));
await aim('battery_station');
await shot('web1b_05_station_work_cell_ready');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'battery') >= 2, 5000, 'take cells');
check(!!s, 'E at the station takes both cells');
await key('KeyQ');
await key('KeyF');
s = await S();
check(s.flashlight.on && s.flashlight.charge > 30, 'Q inserts the cell, F turns the flashlight on', JSON.stringify(s.flashlight));
const hpB = s.hp;
await walk([...SHIP_OUT, [4, 4.8], [15.5, 4.8], [17.7, 3.4], [17.7, 1.2]], 'to thorns', 900000);
await shot('web1b_06_detour_thorns_lit');
check(await walk([[17.7, -6.2], [13, -7.5], [4, -8.4], [1.8, -9.4]], 'detour to clearing', 900000), 'walked the detour to the clearing');
s = await S();
check(s.hp === hpB, 'flashlight kept the thorns back (no damage)', `${hpB} -> ${s.hp}`);
await aim('violet_field_b');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'ore_violet') >= 1, 10000, 'violet B');
check(!!s, 'mined violet ore (trip B)');
await walk([[-3, -8.6], [-7.2, -3.8]], 'to lever');
await aim('shortcut_gate');
await key('KeyE');
s = await waitFor((s) => s.shortcut_open, 5000, 'lever');
check(!!s, 'exit-side lever opens the shortcut home');
await walk([[-6.5, -2.5], [-6.5, 3], [-3, 5], [0, 9.5], [0, 12.6], [0, 14.0], LOCKER], 'home B', 900000);
await aim('cargo_locker');
await key('KeyE');
s = await waitFor((s) => s.trips.length >= 2, 5000, 'trip B');
const tripB = s?.trips[1];
check(!!s && tripB.role === 'work' && tripB.routes[0] === 'detour', 'trip B complete: WORK, out via detour', JSON.stringify(tripB));
check(!!s && s.objective.startsWith('Demo complete'), 'objective: demo complete', s?.objective);
await sleep(300);
await shot('web1b_07_trip_B_complete_demo');

// ---------------- Save, reload page (same origin) ----------------
const { before, after } = await saveAndReload('B', 2, [-1, 15]);
s = after;
check(Math.abs(s.station.time_left_ms - before.station.time_left_ms) < 1500, 'station timer resumes, not restarted', `${before.station.time_left_ms} -> ${s.station.time_left_ms}`);
await shot('web1b_08_after_reload');

// ---------------- Standard death: Beacon + Pod ----------------
await walk([PAD], 'to pad C');
await aim('pet_pad');
await key('KeyE');
await waitFor((s) => s.pet === 'following', 5000, 'follow C');
await walk([...SHIP_OUT, [6.4, 10.4]], 'to cyan');
await aim('cyan_landing_b');
await key('KeyE');
s = await waitFor((s) => count(s.bag, 'ore_cyan') >= 1, 10000, 'cyan');
check(!!s, 'mined cyan ore to carry');
if (s.flashlight.on) await key('KeyF');
await walk([[4, 4.8], [15.5, 4.8], [17.7, 3.4], [17.7, 1.6]], 'into thorns dark', 900000);
s = await waitFor((s) => s.dying, 300000, 'death in thorns');
check(!!s, 'unlit thorns wear the explorer down');
s = await waitFor((s) => !s.dying && s.location === 'ship', 120000, 'respawn');
check(!!s && s.beacon && s.pod && s.hp === 5 && s.roof_visible === false, 'respawn at Clone Bay; Beacon and Pod in the field', JSON.stringify({ beacon: s?.beacon, pod: s?.pod, toast: s?.toast }));
await shot('web1b_09_respawn_clone_bay');
const bpos = s.points.beacon;
const ppos = s.points.pod;
const ax = bpos[0] - ppos[0], az = bpos[2] - ppos[2], al = Math.hypot(ax, az) || 1;
const bx = bpos[0] + (ax / al) * 0.9, bz = Math.max(bpos[2] + (az / al) * 0.9, bpos[0] > 15.8 ? 2.85 : -99);
await walk([...SHIP_OUT, [4, 4.8], [Math.min(bx, 15.4), 4.8], [bx, bz]], 'to beacon', 900000);
await aim('beacon');
await key('KeyE');
s = await waitFor((s) => !s.beacon, 5000, 'beacon recovered');
check(!!s && count(s.bag, 'ore_cyan') >= 1, 'Beacon recovered: items back in the bag');
await sleep(150);
await shot('web1b_10_beacon_recovered');
await walk([[ppos[0], ppos[2] + 1.0]], 'to pod');
await aim('pod');
await key('KeyE');
s = await waitFor((s) => s.pet === 'following' && !s.pod, 5000, 'pod');
check(!!s, 'Pod opened: Lumen follows again');
await key('KeyE');
s = await S();
check(count(s.bag, 'ore_cyan') === 1, 'pressing E again adds nothing', JSON.stringify(s.bag));
await shot('web1b_11_pod_recovered');

// Small window HUD check.
await page.setViewportSize({ width: 960, height: 540 });
await sleep(1200);
await shot('web1b_12_small_window_960x540');

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
log('trip A', JSON.stringify(tripA), 'trip B', JSON.stringify(tripB), 'fps', (await S()).fps);
await browser.close();
const failed = results.filter((r) => !r.ok).length;
log(`WEB 1B PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
