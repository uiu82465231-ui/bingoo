// Phase 4B survey drone Web playthrough with real keyboard/mouse input
// (Chromium, fresh profile, local release). Start: the Phase 4B build's SaveV3
// right after the rover repair (save_v3_drone_start.json: survey done, rover
// repaired at the bay, 2 station cells in the bag, explorer by the cradle).
// The new-game -> rover part is covered by the Survey and Rover Web runs and
// the whole loop from a new game by tests/integration/test_drone_scene.gd.
//   E at the cradle (set up) -> G launch -> WASD fly east over the quarry
//   chunks -> E scan (pin) -> K + reload after "Game saved" (on foot, drone
//   stowed, pin kept) -> G, fly west to the range limit holding A (auto
//   return; A still held after docking must not walk) -> drive the rover to
//   the pin -> mine the vein out -> load -> drive back -> Spore moon and back
//   (rover, cargo and pin kept) -> unload -> C craft.
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_playthrough_drone.mjs "http://localhost:8000/index.html?noenemy" out_dir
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
const START = readFileSync(join(here, '../fixtures/saves/save_v3_drone_start.json'), 'utf8');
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


// Fly the drone with W/A/S/D pulses toward each point (W = north, -Z).
async function fly(points, label, timeoutMs = 600000) {
  const end = Date.now() + timeoutMs;
  for (const [x, z] of points) {
    while (Date.now() < end) {
      const s = await S();
      if (s.drone.mode !== 'flying') { log(`drone not flying (${label}): ${s.drone.mode} ${s.drone.return_reason}`); await setKeys(new Set()); return false; }
      const dx = x - s.drone.body[0], dz = z - s.drone.body[2];
      const dist = Math.hypot(dx, dz);
      if (dist < 1.2) break;
      // Keys stay held between polls (short pulses can fall between frames
      // at software-GL frame rates); the set changes only with the direction.
      const want = new Set();
      if (Math.abs(dx) / dist > 0.35) want.add(dx > 0 ? 'KeyD' : 'KeyA');
      if (Math.abs(dz) / dist > 0.35) want.add(dz > 0 ? 'KeyS' : 'KeyW');
      await setKeys(want);
      await sleep(100);
    }
  }
  await setKeys(new Set());
  await ticks(0.4);
  const s = await S();
  const [x, z] = points[points.length - 1];
  const ok = Math.hypot(x - s.drone.body[0], z - s.drone.body[2]) < 2.0;
  if (!ok) log(`fly ${label} ended at ${s.drone.body}`);
  return ok;
}

// The straight-line walker has no pathing: when a walk stalls (rover in the
// way), detour sideways and try again.
async function walkAround(target, label) {
  if (await walk([target], label)) return true;
  for (const [ox, oz] of [[-2.2, 0], [2.2, 0], [0, 2.2], [0, -2.2]]) {
    const p = (await S()).pos;
    await walk([[p[0] + ox, p[2] + oz]], `${label} detour`);
    if (await walk([target], label)) return true;
  }
  return false;
}
// Stand 1.3 m from the vein on the side away from the parked rover.
async function veinStand() {
  const s = await S();
  const v = s.points.hollow_cyan_vein;
  const b = s.rover.body;
  let best = null, bestD = -1;
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2;
    const c = [v[0] + Math.cos(a) * 1.3, v[2] + Math.sin(a) * 1.3];
    if (c[0] < 28.8 || c[0] > 35.2 || c[1] < -10.2 || c[1] > -2.8) continue;
    const d = Math.hypot(c[0] - b[0], c[1] - b[2]);
    if (d > bestD) { bestD = d; best = c; }
  }
  return best ?? VEIN_STAND;
}

const CRADLE_STAND = [1.6, 8.7];
const LAUNCH = [-1.0, 5.0];
const FLY_OUT = [[14, 5.0], [26, 5.0], [34.0, 0.5], [32.0, -5.5]];
const TO_PIN = [[-3.0, 5.0], [8.0, 5.0], [19.5, 5.0], [27.0, 5.0], [34.0, 3.5], [34.0, -1.5], [34.0, -3.2]];   // park ~4 m from the vein
const BACK = [[34.0, -1.5], [34.0, 3.5], [26.0, 5.0], [19.5, 5.0], [8.0, 5.0], [0.0, 5.0], [-2.6, 5.6], [-3.0, 7.4]];
const VEIN_STAND = [31.4, -5.9];
const STATION = [-2.1, 14.7];
const COCKPIT = [-1.85, 15.6];

await page.goto(url);
await boot();
await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, START]);
await page.reload();
await boot();
let s = await S();
check(s.rover.unlocked && !s.drone.unlocked && count(s.bag, 'battery') === 2 && s.objective.startsWith('Drone: Set up'),
  'start save: rover repaired, drone locked, 2 cells, objective points at the cradle', s.objective);
await shot('drone_web_01_cradle');

check(await walk([CRADLE_STAND], 'to the cradle'), 'walked to the drone cradle');
await aim('drone_cradle');
s = await S();
check(s.prompt.includes('Set up the survey drone') && s.prompt.includes('have 2'), 'cradle prompt lists the cells', s.prompt);
s = await useAt('drone_cradle', 'KeyE', (s) => s.drone.unlocked, 'unlock');
check(!!s && count(s.bag, 'battery') === 0, 'E: drone set up with 2 cells', s?.toast);

check(await walk([LAUNCH], 'to open ground'), 'walked to open ground');
s = await waitFor((s) => s.drone.hud.includes('[G] Launch drone'), 5000, 'G hint');
check(!!s, 'HUD offers [G] Launch drone on open ground', (await S()).drone.hud);
const launchPos = (await S()).pos;
await key('KeyG');
s = await waitFor((s) => s.drone.mode === 'flying', 5000, 'launch');
check(!!s && s.drone.camera_on_drone && s.drone.remote && s.prompt.startsWith('DRONE') && s.prompt.includes('[G] Recall') && !s.prompt.includes('[E] Scan'),
  'G: flying, camera on the drone, HUD shows energy/range and only fly + recall', s?.prompt);
await shot('drone_web_02_launched');

const seen = new Set();
let flewOk = true;
for (const leg of FLY_OUT) {
  flewOk = (await fly([leg], 'out')) && flewOk;
  for (const id of (await S()).rover.resident) seen.add(id);
}
s = await S();
check(Math.hypot(s.drone.body[0] - 32.0, s.drone.body[2] + 7.0) < 6.5, 'flew east over the quarry into scan range of the hollow with WASD', `${s.drone.body} (legs exact: ${flewOk})`);
check(seen.has('QuarryRoad') && seen.has('QuarryPit') && seen.has('QuarryHollow'), 'quarry road, pit and hollow chunks streamed around the drone', [...seen].join(','));
check(Math.hypot(s.pos[0] - launchPos[0], s.pos[2] - launchPos[2]) < 0.1, 'explorer still at the launch point', `${s.pos}`);
s = await waitFor((s) => s.drone.scan_available && s.prompt.includes('[E] Scan'), 8000, 'scan offered');
check(!!s, 'in range: HUD offers [E] Scan', (await S()).prompt);
await shot('drone_web_03_scan_range');
await key('KeyE');
s = await waitFor((s) => s.drone.pin === 'hollow_cyan_vein', 6000, 'pin');
check(!!s && s.drone.pin_visible && s.drone.hud.includes('PIN · Hollow cyan vein'), 'E: vein found and pinned, pin on the HUD', s?.drone?.hud);
await key('KeyE');
await ticks(0.4);
s = await S();
check(s.drone.found.length === 1 && s.drone.pin === 'hollow_cyan_vein', 'E again: same pin, nothing new');
await shot('drone_web_04_pinned');

let r = await saveAndReloadRover('mid-flight');
check(r.saved.drone.pin === 'hollow_cyan_vein', 'K mid-flight: save carries the pin');
check(r.after.drone.mode === 'stowed' && !r.after.drone.remote && !r.after.drone.camera_on_drone
  && Math.hypot(r.after.pos[0] - launchPos[0], r.after.pos[2] - launchPos[2]) < 0.5 && r.after.drone.pin === 'hollow_cyan_vein' && r.after.drone.pin_visible,
  'reload: on foot at the launch point, drone stowed, pin kept', `${r.after.pos}`);

// Auto return at the range limit, holding A the whole time.
await key('KeyG');
s = await waitFor((s) => s.drone.mode === 'flying', 5000, 'launch 2');
check(!!s, 'launched again after the reload');
const before = (await S()).pos;
await page.keyboard.down('KeyA');
s = await waitFor((s) => s.drone.mode !== 'flying', 240000, 'auto return');
check(!!s && s.drone.return_reason === 'range', 'range limit: the drone turns back by itself', s?.drone?.return_reason);
s = await waitFor((s) => s.drone.mode === 'stowed', 240000, 'docked');
check(!!s && !s.drone.remote && !s.drone.camera_on_drone, 'docked: camera and control back on the explorer');
await ticks(1.0);
s = await S();
check(Math.hypot(s.pos[0] - before[0], s.pos[2] - before[2]) < 0.05, 'A still held after the return: the explorer does not walk', `${before} -> ${s.pos}`);
await page.keyboard.up('KeyA');
await ticks(0.3);
await key('KeyD');
await ticks(0.3);
s = await S();
check(Math.hypot(s.pos[0] - before[0], s.pos[2] - before[2]) > 0.2, 'after releasing, a new press walks again');

// Drive the rover to the pin.
check(await standBy('rover_01'), 'at the rover seat');
s = await useAt('rover_01', 'KeyE', (s) => s.rover.driving, 'board');
check(!!s && s.drone.hud.includes('PIN') && s.prompt.startsWith('DRIVING'), 'driving: pin on its own HUD line, prompt unchanged', s?.drone?.hud);
check(s.objective.includes('Drive the rover to the pin'), 'objective: drive to the pin', s.objective);
let arr = await arrive(TO_PIN, 'to the pin', 'hollow');
check(arr.ok, 'drove east through the pond passage and the pit gap into the Hollow (zone hollow, stopped)', arr.detail);
await key('KeyE');
s = await waitFor((s) => !s.rover.driving, 5000, 'exit');
check(!!s, 'E: out in the hollow');
await shot('drone_web_05_hollow');
check(await walkAround(await veinStand(), 'to the vein'), 'walked to the vein (side away from the rover)');
for (let i = 0; i < 5; i++) {
  const b = count((await S()).bag, 'ore_cyan');
  for (let tries = 0; tries < 3; tries++) {
    await aim('hollow_cyan_vein');
    const pre = await S();
    if (!pre.prompt.includes('Mine')) {
      log(`mine: prompt is '${pre.prompt}' at ${pre.pos}, re-walking`);
      if (pre.rover.driving) { await stopRover(); await key('KeyE'); await waitFor((s) => !s.rover.driving, 5000, 'exit'); }
      await walkAround(await veinStand(), 'to the vein again');
      continue;
    }
    await key('KeyE');
    await ticks(1.0);
    const now = await S();
    if (count(now.bag, 'ore_cyan') > b || (i === 4)) break;
    log(`mine retry ${tries + 1} (prompt: ${now.prompt})`);
  }
}
s = await S();
check(count(s.bag, 'ore_cyan') === 4 && s.drone.hud.includes('mined out'), 'mined the vein out: 4 cyan, pin says mined out', `${JSON.stringify(s.bag)} ${s.drone.hud}`);
check(await standBy('rover_01_cargo'), 'at the cargo hold');
s = await useAt('rover_01_cargo', 'KeyE', (s) => count(s.rover.cargo, 'ore_cyan') === 4, 'load');
check(!!s && s.toast.includes('Loaded 4 Cyan ore'), 'E: 4 cyan into the rover', s?.toast);
check(await standBy('rover_01'), 'back at the seat');
s = await useAt('rover_01', 'KeyE', (s) => s.rover.driving, 'board 2');
arr = await arrive(BACK, 'back to the bay', 'bay');
check(arr.ok, 'drove back west through the pond passage into the Rover Bay (zone bay, stopped)', arr.detail);
s = await S();
check(s.rover.in_bay, 'parked in the bay', `${s.rover.body}`);
// The bay radius reaches the ship ramp: parked across the ramp foot, the
// rover blocks the walk-in, so move it aside first as a player would.
s = await S();
if (Math.hypot(s.rover.body[0] - 0.0, s.rover.body[2] - 11.2) < 3.2) {
  log(`rover parked at the ship ramp foot (${s.rover.body}): moving it aside`);
  arr = await arrive([[-1.5, 8.0], [-3.6, 6.6]], 'clear the ramp', 'bay');
  check(arr.ok, 'moved the rover aside, still in the bay', arr.detail);
}
await key('KeyE');
await waitFor((s) => !s.rover.driving, 5000, 'exit 2');

// Cross-planet with cargo aboard: rover, cargo and the drone pin as saved.
const beforeTrip = await S();
check(await walkPath([[-1.0, 9.6], [0, 10.6], [0, 12.6], [0.3, 14.2], COCKPIT], 'to the cockpit'), 'walked aboard to the cockpit');
s = await useAt('star_map', 'KeyE', (s) => s.p2b.map_open, 'map');
check(!!s && s.p2b.map_selected === 'spore_moon', 'Star Map open, Spore moon selected', s?.p2b?.map_selected);
await key('KeyE');
s = await waitFor((s) => s.p2b.planet === 'spore_moon' && !s.p2b.map_open, 20000, 'travel');
check(!!s && !s.drone.pin_visible && !s.drone.hud.includes('PIN') && !s.drone.hud.includes('[G]'), 'on the Spore moon: no pin, no drone', s?.drone?.hud);
s = await useAt('star_map', 'KeyE', (s) => s.p2b.map_open, 'map home');
check(!!s && s.p2b.map_selected === 'forest_planet', 'Star Map: home selected', s?.p2b?.map_selected);
await key('KeyE');
s = await waitFor((s) => s.p2b.planet === 'forest_planet' && !s.p2b.map_open, 20000, 'home');
check(!!s && Math.hypot(s.rover.body[0] - beforeTrip.rover.body[0], s.rover.body[2] - beforeTrip.rover.body[2]) < 0.05
  && count(s.rover.cargo, 'ore_cyan') === 4 && s.drone.pin === 'hollow_cyan_vein' && s.drone.pin_visible && s.drone.hud.includes('mined out'),
  'home again: rover where parked, 4 cyan aboard, pin back (mined out)', `${s?.rover?.body} ${JSON.stringify(s?.rover?.cargo)} ${s?.drone?.hud}`);
check(await walkPath([[0.3, 14.2], [0, 12.6], [0, 10.6]], 'out of the ship'), 'walked back out of the ship');
check(await standBy('rover_01_cargo'), 'at the cargo hold in the bay');
const lockerBefore = count((await S()).locker, 'ore_cyan');
s = await useAt('rover_01_cargo', 'KeyE', (s) => count(s.locker, 'ore_cyan') === lockerBefore + 4, 'unload');
check(!!s && s.drone.hauled, 'E: 4 scanned cyan into the ship locker', s?.toast);
check(await walkPath([[-1.0, 9.6], [0, 10.6], [0, 12.6], [0.3, 14.2], STATION], 'to the station'), 'walked aboard to the battery station');
const cells = count((await S()).bag, 'battery');
s = await useAt('battery_station', 'KeyC', (s) => count(s.bag, 'battery') === cells + 1, 'craft');
check(!!s && s.drone.crafted && count(s.locker, 'ore_cyan') === lockerBefore + 2, 'C: a cell crafted from the scanned ore, loop complete', s?.toast);
await shot('drone_web_06_crafted');
r = await saveAndReloadRover('after the craft');
check(r.after.drone.crafted && r.after.drone.pin === 'hollow_cyan_vein', 'reload keeps the finished survey loop');

log(`drive FPS min ${Math.min(...fps)} (SwiftShader software GL)`);
check(!stalls.some(inPassage), 'no rover stall in the pond passage, east or west', JSON.stringify(stalls.filter(inPassage)));
log(`drive stalls backed out of (all areas): ${JSON.stringify(stalls)}`);
check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
await browser.close();
const failed = results.filter((x) => !x.ok).length;
log(`WEB DRONE PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
