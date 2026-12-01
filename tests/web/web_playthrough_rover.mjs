// Phase 4A Rover Web playthrough with real keyboard/mouse input (Chromium,
// fresh profile, local release). Start: the Phase 4A build's SaveV3 at the
// bottom of the Lookout return ramp (survey repaired, reward claimed: 2 cells
// in the bag) -- the new-game -> survey part is the survey Web run.
//   walk to the bay -> E repair (2 cells) -> E drive -> fork band east ->
//   forest gap -> quarry road across the x 28 seam -> pit -> E out -> mine 3
//   cyan -> E load cargo -> E drive -> K (while driving) + reload -> drive
//   back to the bay -> E out -> K (parked with cargo) + reload -> E unload
//   into the ship locker -> C craft a cell at the battery station.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_rover.mjs "http://localhost:8000/index.html?noenemy" out_dir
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
const START = readFileSync(join(here, '../fixtures/saves/save_v3_rover_start.json'), 'utf8');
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
  await page.waitForFunction(target => window.__starlit.game_time_s >= target, now + seconds, { timeout: 180000 });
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
// Two passes: at low frame rates the camera may still be settling after a
// walk, so the first screen point can be stale. A target closer than 120 px
// to the explorer on screen is pushed out along its direction, so the cursor
// never lands on the explorer's own feet (no usable facing there).
async function aim(name) {
  for (let pass = 0; pass < 2; pass++) {
    const s = await S();
    const p = s.points_screen[name];
    if (p) {
      let [x, y] = p;
      const [px, py] = s.screen;
      const vx = x - px, vy = y - py;
      const len = Math.hypot(vx, vy);
      if (len < 120) {
        const ux = len > 1 ? vx / len : 0, uy = len > 1 ? vy / len : 1;
        x = px + ux * 120;
        y = py + uy * 120;
      }
      await page.mouse.move(x, y);
    }
    await ticks(0.4);
  }
}
// Screenshots are evidence, not checks: a timeout under CPU load is logged and skipped.
async function shot(name) {
  try {
    await page.screenshot({ path: `${outDir}/${name}.png`, timeout: 90000 });
    log(`screenshot ${name}`);
  } catch (e) {
    log(`screenshot ${name} skipped: ${String(e).split('\n')[0]}`);
  }
}
const count = (list, id) => (list ?? []).filter((s) => s.item_id === id).reduce((a, s) => a + s.count, 0);

async function saveAndReload(label) {
  const before = await S();
  await page.keyboard.down('KeyK');
  await page.waitForFunction(() => window.__starlit?.toast === 'Game saved', null, { timeout: 120000 });
  await page.reload();
  await page.keyboard.up('KeyK');
  await boot();
  const after = await S();
  log(`reload ${label}: pos ${after.pos} survey ${JSON.stringify(after.survey)} bag ${JSON.stringify(after.bag)}`);
  return { before, after };
}


async function saveAndReloadRover(label) {
  const before = await S();
  await page.keyboard.down('KeyK');
  await page.waitForFunction(() => window.__starlit?.toast === 'Game saved', null, { timeout: 120000 });
  await page.keyboard.up('KeyK');
  const raw = await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY);
  await page.reload();
  await boot();
  const after = await S();
  log(`reload ${label}: pos ${after.pos} rover ${JSON.stringify(after.rover)}`);
  return { before, after, saved: JSON.parse(raw) };
}

// Steer the rover with W/A/D pulses toward each point (A turns left).
const fps = [];
// Every stall the drive helper had to back out of (logged even though it recovers).
const stalls = [];
const inPassage = (st) => st.zone === 'passage' || (st.x > 8.5 && st.x < 19.5 && st.z > 2.0 && st.z < 7.0);
async function drive(points, label, timeoutMs = 1800000) {
  const end = Date.now() + timeoutMs;
  let lastBody = null, stuckPolls = 0;
  for (const [x, z] of points) {
    while (Date.now() < end) {
      const s = await S();
      if (!s.rover.driving) { log(`not driving (${label})`); return false; }
      const [bx, , bz] = s.rover.body;
      const dx = x - bx, dz = z - bz;
      if (Math.hypot(dx, dz) < 1.2) break;
      let diff = Math.atan2(dx, dz) - s.rover.body_yaw;
      while (diff > Math.PI) diff -= 2 * Math.PI;
      while (diff < -Math.PI) diff += 2 * Math.PI;
      const want = new Set();
      if (diff > 0.12) want.add('KeyA');
      if (diff < -0.12) want.add('KeyD');
      if (Math.abs(diff) < 1.2 || s.rover.speed < 1.5) want.add('KeyW');
      fps.push(s.fps);
      // Stuck on a corner (no progress while W is held): back up, then go on,
      // as a player would.
      if (lastBody && Math.hypot(bx - lastBody[0], bz - lastBody[1]) < 0.03 && want.has('KeyW')) stuckPolls++; else stuckPolls = 0;
      lastBody = [bx, bz];
      if (stuckPolls > 12) {
        log(`drive ${label}: stuck at ${bx},${bz} zone ${s.rover.zone} yaw ${s.rover.body_yaw}, reversing`);
        stalls.push({ label, x: bx, z: bz, zone: s.rover.zone, yaw: s.rover.body_yaw });
        await setKeys(new Set(['KeyS', diff > 0 ? 'KeyD' : 'KeyA']));
        await ticks(1.2);
        await setKeys(new Set());
        await ticks(0.3);
        stuckPolls = 0;
        continue;
      }
      await setKeys(want);
      await sleep(120);
    }
  }
  await setKeys(new Set());
  const [x, z] = points[points.length - 1];
  const s = await S();
  const ok = Math.hypot(x - s.rover.body[0], z - s.rover.body[2]) < 1.6;
  if (!ok) log(`drive ${label} ended at ${s.rover.body}`);
  return ok;
}
async function stopRover() {
  await page.keyboard.down('ShiftLeft');
  await waitFor((s) => s.rover.speed === 0, 20000, 'rover stopped');
  await page.keyboard.up('ShiftLeft');
  await ticks(0.3);
}
// Arrival by the game's own rule: the rover is in `zone` (rover debug zone:
// bay, road, pit, hollow...) and has stopped; the camera gets time to settle
// before anything is aimed. The exact final waypoint is only logged.
async function arrive(points, label, zone) {
  const precise = await drive(points, label);
  await stopRover();
  await ticks(0.6);
  const s = await S();
  const [x, z] = points[points.length - 1];
  const dist = Math.hypot(x - s.rover.body[0], z - s.rover.body[2]);
  const ok = s.rover.zone === zone && s.rover.speed === 0 && s.rover.driving;
  const detail = `zone ${s.rover.zone} speed ${s.rover.speed} at ${s.rover.body} (${dist.toFixed(2)} m from the last waypoint, waypoint check ${precise ? 'met' : 'missed'})`;
  if (!ok || !precise) log(`arrive ${label}: ${detail}`);
  return { ok, detail };
}
// Fixed standing spots for points that are not on the rover (stepping away
// from the rover would put the station user next to the Star Map).
const STANDS = { battery_station: [-2.1, 14.7], star_map: [-1.85, 15.6], drone_cradle: [1.6, 8.7] };
async function standBy(pointName, away = 0.7) {
  if (STANDS[pointName]) return walkAroundTo(STANDS[pointName], `to ${pointName}`);
  const s = await S();
  // The seat is the rover centre: walk to the rover's checked exit spot.
  if (pointName === 'rover_01' && s.rover.exit_spot) {
    return walkAroundTo([s.rover.exit_spot[0], s.rover.exit_spot[2]], 'to the rover side');
  }
  const p = s.points[pointName];
  const b = s.rover.body;
  const dx = p[0] - b[0], dz = p[2] - b[2];
  const d = Math.hypot(dx, dz) || 1;
  return walkAroundTo([p[0] + dx / d * away, p[2] + dz / d * away], `to ${pointName}`);
}
// Straight-line walker plus sideways detours when a walk stalls (a rock or
// the rover in the way), as a player would walk around.
async function walkAroundTo(target, label) {
  if (await walk([target], label)) return true;
  for (const [ox, oz] of [[-2.2, 0], [2.2, 0], [0, 2.2], [0, -2.2]]) {
    const p = (await S()).pos;
    await walk([[p[0] + ox, p[2] + oz]], `${label} detour`);
    if (await walk([target], label)) return true;
  }
  return false;
}
// What the prompt must show before E/C is pressed at each point (the player
// reads the prompt; pressing at the wrong target mines or loads by mistake).
const EXPECT = { rover_01: 'over', rover_01_cargo: 'Rover cargo', drone_cradle: 'rone', battery_station: 'ell', star_map: 'Star Map' };
// A multi-point walk where each leg may detour (the parked rover can stand
// on the straight line between the bay and the ship ramp).
async function walkPath(points, label) {
  for (const pt of points) {
    if (!(await walkAroundTo(pt, label))) return false;
  }
  return true;
}
async function useAt(pointName, k, pred, label) {
  for (let tries = 0; tries < 3; tries++) {
    await aim(pointName);
    const s0 = await S();
    const want = EXPECT[pointName] ?? '';
    if (s0.prompt === '' || (want !== '' && !s0.prompt.includes(want))) {
      log(`${label}: prompt '${s0.prompt}' is not the ${pointName} prompt at ${s0.pos} (point ${s0.points[pointName]}), walking closer`);
      await shot(`rover_web_debug_${label.replace(/\W/g, '_')}_${tries}`);
      await standBy(pointName, 0.5);
      continue;
    }
    await key(k);
    const s = await waitFor(pred, 4000, label);
    if (s) return s;
    log(`${label}: retry ${tries + 1} (prompt: ${s0.prompt}) pos ${s0.pos} point ${s0.points[pointName]} rover ${s0.rover.body} yaw ${s0.rover.body_yaw}`);
  }
  return null;
}

const BAY_APPROACH = [[-6.6, 2.0], [-6.6, 5.0], [-0.9, 5.2], [-0.9, 6.9]];
const OUT = [[-3.0, 5.0], [4.0, 5.0], [12.0, 5.0], [19.0, 5.0], [24.0, 5.0]];
const PIT = [[29.6, 5.0], [30.5, 8.3]];   // park clear of the ore (33, 6.6)
const BACK = [[26.0, 5.0], [19.5, 5.0], [10.0, 5.0], [0.0, 5.0], [-2.6, 5.6], [-3.0, 7.4]];
const STATION = [-2.1, 14.7];

await page.goto(url);
await boot();
await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, START]);
await page.reload();
await boot();
let s = await S();
check(Math.hypot(s.pos[0] + 8.9, s.pos[2] - 2.0) < 0.6 && s.survey.repaired && !s.rover.unlocked && count(s.bag, 'battery') === 2,
  'start save opens at the ramp bottom: survey online, rover broken, 2 cells', `${s.pos} ${JSON.stringify(s.bag)}`);
await shot('rover_web_01_bay_from_ramp');

check(await walk(BAY_APPROACH, 'to the rover seat'), 'walked from the ramp to the rover bay');
await aim('rover_01');
s = await S();
check(s.prompt.includes('Repair rover') && s.prompt.includes('have 2'), 'seat prompt lists the 2 cells', s.prompt);
s = await useAt('rover_01', 'KeyE', (s) => s.rover.unlocked, 'repair');
check(!!s && count(s.bag, 'battery') === 0, 'E: rover repaired with 2 cells', s?.toast);
s = await useAt('rover_01', 'KeyE', (s) => s.rover.driving, 'board');
check(!!s && s.rover.player_hidden && s.rover.camera_on_rover && s.prompt.startsWith('DRIVING'), 'E: driving, camera on the rover, HUD keys', s?.prompt);
await shot('rover_web_02_driving_bay');

let arr = await arrive(OUT, 'out east', 'road');
check(arr.ok, 'drove the fork band east through the pond passage to the quarry road (zone road, stopped)', arr.detail);
s = await S();
check(s.rover.resident.includes('QuarryRoad'), 'quarry road chunk streamed around the rover', JSON.stringify(s.rover.resident));
const ys = [];
let seamFps = [];
const seamEnd = Date.now() + 120000;
// Across the seam: record height and FPS each poll.
for (const [x, z] of PIT) {
  while (Date.now() < seamEnd) {
    const q = await S();
    ys.push(q.rover.body[1]);
    seamFps.push(q.fps);
    if (Math.hypot(x - q.rover.body[0], z - q.rover.body[2]) < 1.2) break;
    let diff = Math.atan2(x - q.rover.body[0], z - q.rover.body[2]) - q.rover.body_yaw;
    while (diff > Math.PI) diff -= 2 * Math.PI;
    while (diff < -Math.PI) diff += 2 * Math.PI;
    const want = new Set(['KeyW']);
    if (diff > 0.12) want.add('KeyA');
    if (diff < -0.12) want.add('KeyD');
    await setKeys(want);
    await sleep(120);
  }
}
await setKeys(new Set());
await stopRover();
s = await S();
check(s.rover.body[0] > 28.5 && s.rover.body[2] > 7.0 && s.rover.resident.includes('QuarryPit'), 'crossed the x 28 seam into the pit', `${s.rover.body}`);
check(Math.max(...ys) - Math.min(...ys) < 0.05, `floor height steady across the seam (${Math.min(...ys)}..${Math.max(...ys)})`);
log(`seam FPS min ${Math.min(...seamFps)} max ${Math.max(...seamFps)} (SwiftShader software GL)`);
await shot('rover_web_03_quarry');
await key('KeyE');
s = await waitFor((s) => !s.rover.driving, 5000, 'exit');
check(!!s && !s.rover.player_hidden && Math.abs(s.pos[1]) < 0.15, 'E: out on the quarry floor beside the rover', `${s?.pos}`);

check(await walk([[31.9, 5.6]], 'to the quarry ore'), 'walked to the cyan quarry ore');
for (let i = 0; i < 3; i++) {
  const before = count((await S()).bag, 'ore_cyan');
  for (let tries = 0; tries < 3; tries++) {
    await aim('quarry_cyan_a');
    await key('KeyE');
    await ticks(1.0);
    if (count((await S()).bag, 'ore_cyan') > before) break;
    log(`mine retry ${tries + 1}`);
  }
}
s = await S();
check(count(s.bag, 'ore_cyan') === 3, 'mined 3 cyan at quarry_cyan_a', JSON.stringify(s.bag));
check(await standBy('rover_01_cargo'), 'at the rover cargo hold');
s = await useAt('rover_01_cargo', 'KeyE', (s) => count(s.rover.cargo, 'ore_cyan') === 3, 'load');
check(!!s && count(s.bag, 'ore_cyan') === 0 && s.toast.includes('Loaded 3 Cyan ore'), 'E: 3 cyan into the rover, toast shows the amount', s?.toast);
await key('KeyE');
await ticks(0.4);
s = await S();
check(count(s.rover.cargo, 'ore_cyan') === 3 && s.toast.includes('No ore'), 'E again: nothing moved', s.toast);
await shot('rover_web_04_loaded');

check(await standBy('rover_01'), 'back at the seat');
s = await useAt('rover_01', 'KeyE', (s) => s.rover.driving, 'board 2');
check(!!s, 'driving again with the cargo');
let r = await saveAndReloadRover('while driving');
check(r.saved.rover.cargo.length === 1 && Math.hypot(r.saved.rover.position[0] - r.before.rover.body[0], r.saved.rover.position[2] - r.before.rover.body[2]) < 0.1,
  'K while driving: rover saved where it stands with its cargo');
check(!r.after.rover.driving && Math.hypot(r.after.pos[0] - r.after.rover.body[0], r.after.pos[2] - r.after.rover.body[2]) < 2.7
  && count(r.after.rover.cargo, 'ore_cyan') === 3 && Math.hypot(r.after.rover.body[0] - r.before.rover.body[0], r.after.rover.body[2] - r.before.rover.body[2]) < 0.1,
  'reload: on foot beside the rover, cargo intact', `${r.after.pos} / ${r.after.rover.body}`);

check(await standBy('rover_01'), 'at the seat after the reload');
s = await useAt('rover_01', 'KeyE', (s) => s.rover.driving, 'board 3');
arr = await arrive(BACK, 'back to the bay', 'bay');
check(arr.ok, 'drove back west through the pond passage into the Rover Bay (zone bay, stopped)', arr.detail);
s = await S();
check(s.rover.in_bay, 'parked in the bay', `${s.rover.body}`);
await key('KeyE');
s = await waitFor((s) => !s.rover.driving, 5000, 'exit 2');
check(!!s, 'E: out at the bay');
await shot('rover_web_05_bay_parked');
r = await saveAndReloadRover('parked with cargo');
check(count(r.after.rover.cargo, 'ore_cyan') === 3 && r.after.rover.in_bay && !r.after.rover.driving, 'K + reload parked with cargo: cargo and parking kept');

check(await standBy('rover_01_cargo'), 'at the cargo hold in the bay');
await aim('rover_01_cargo');
s = await S();
check(s.prompt.includes('Unload ore into the ship locker'), 'bay prompt: unload into the ship locker', s.prompt);
const lockerBefore = count(s.locker, 'ore_cyan');
s = await useAt('rover_01_cargo', 'KeyE', (s) => count(s.locker, 'ore_cyan') === lockerBefore + 3, 'unload');
check(!!s && s.rover.cargo.length === 0 && s.rover.delivered && s.toast.includes('Unloaded 3 Cyan ore'), 'E: 3 cyan into the ship locker', s?.toast);
check(s.objective.includes('Craft a battery cell') || s.objective.includes('Return to the ship'), 'objective after the unload', s.objective);

check(await walkPath([[-1.0, 9.6], [0, 10.6], [0, 12.6], [0.3, 14.2], STATION], 'to the station'), 'walked aboard to the battery station');
const cells = count((await S()).bag, 'battery');
s = await useAt('battery_station', 'KeyC', (s) => count(s.bag, 'battery') === cells + 1, 'craft');
check(!!s && count(s.locker, 'ore_cyan') === lockerBefore + 1 && s.rover.crafted, 'C: a cell crafted from the hauled cyan (locker -2), haul complete', JSON.stringify(s?.locker));
await shot('rover_web_06_crafted');
r = await saveAndReloadRover('after the craft');
check(r.after.rover.crafted && count(r.after.bag, 'battery') === cells + 1, 'reload keeps the finished haul');

log(`drive FPS min ${Math.min(...fps)} median ${fps.sort((a, b) => a - b)[Math.floor(fps.length / 2)]} (SwiftShader software GL)`);
check(!stalls.some(inPassage), 'no rover stall in the pond passage, east or west', JSON.stringify(stalls.filter(inPassage)));
log(`drive stalls backed out of (all areas): ${JSON.stringify(stalls)}`);
check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB ROVER PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
