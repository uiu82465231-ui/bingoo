// Short Web repro of the westbound pond-passage stall (Web Rover "back to
// the bay" leg). Loads save_v3_rover_quarry.json (rover repaired, 3 cyan
// aboard) with the rover moved to the suite's pose (30.5, 8.3) nose south,
// boards, and drives the same
// BACK waypoints with the same pulsed W/A/D driver as
// web_playthrough_rover.mjs. Every poll is logged as JSON (wall time, game
// time, real frame interval from requestAnimationFrame, body, yaw, speed,
// zone, keys held, chunk loads/unloads) to <out_dir>/pond_repro.jsonl, plus
// each stall the driver backs out of.
//   node tests/web/web_rover_pond_repro.mjs "http://localhost:8000/index.html?noenemy" out_dir [driver]
// driver: "wall" = the suite's old driver (wall-clock 120 ms pulses, stall =
// 13 polls without movement while W is held, kept here for comparison);
// "suite" = the suite's current driver (tests/web/rover_driver.mjs).
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, appendFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(import.meta.url)('playwright');
import { makeDriver, inPassage as passage } from './rover_driver.mjs';

const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const driver = process.argv[4] ?? 'wall';
const here = dirname(fileURLToPath(import.meta.url));
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
// Same pose the full suite boards from before "back to the bay": parked at
// the end of PIT (30.5, 8.3), nose south.
const startSave = JSON.parse(readFileSync(join(here, '../fixtures/saves/save_v3_rover_quarry.json'), 'utf8'));
startSave.rover.position = [30.5, -0.05, 8.3];
startSave.rover.yaw = 0.27;
startSave.checkpoint_position = [31.8, 0.0, 8.3];   // beside the seat
const START = JSON.stringify(startSave);
const LOG = join(outDir, `pond_repro_${driver}.jsonl`);
writeFileSync(LOG, '');
const t0 = Date.now();
const log = (...a) => console.log(`[${((Date.now() - t0) / 1000).toFixed(0)}s]`, ...a);

const browser = await chromium.launch({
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
  // Real frame intervals (ms) since the last read.
  await page.evaluate(() => {
    window.__ft = [];
    let last = performance.now();
    const tick = (t) => { window.__ft.push(t - last); last = t; requestAnimationFrame(tick); };
    requestAnimationFrame(tick);
  });
}
const frames = () => page.evaluate(() => { const f = window.__ft; window.__ft = []; return f; });
async function ticks(seconds) {
  const now = (await S()).game_time_s;
  await page.waitForFunction(target => window.__starlit.game_time_s >= target, now + seconds, { timeout: 180000 });
}
const held = new Set();
async function setKeys(want) {
  for (const k of [...held]) if (!want.has(k)) { await page.keyboard.up(k); held.delete(k); }
  for (const k of want) if (!held.has(k)) { await page.keyboard.down(k); held.add(k); }
}

const BACK = [[26.0, 5.0], [19.5, 5.0], [10.0, 5.0], [0.0, 5.0], [-2.6, 5.6], [-3.0, 7.4]];
const stalls = [];
async function drive(points, label) {
  const end = Date.now() + 1800000;
  let lastBody = null, stuckPolls = 0, stillSince = null;
  for (const [x, z] of points) {
    while (Date.now() < end) {
      const s = await S();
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
      const moved = lastBody ? Math.hypot(bx - lastBody[0], bz - lastBody[1]) : 1;
      const ft = await frames();
      appendFileSync(LOG, JSON.stringify({ wall: Date.now() - t0, game: s.game_time_s, fps: s.fps,
        frames: ft.length, max_frame_ms: ft.length ? Math.round(Math.max(...ft)) : null, x: +bx.toFixed(3), z: +bz.toFixed(3),
        yaw: s.rover.body_yaw, speed: s.rover.speed, zone: s.rover.zone, target: [x, z], keys: [...want],
        moved: +moved.toFixed(4), loads: s.rover.loads, unloads: s.rover.unloads, resident: s.rover.resident }) + '\n');
      if (driver === 'game') {
        // Same rule as web_playthrough_rover.mjs drive(): lift W for sharp
        // turns above 4.5 m/s, turn pulses timed in game time.
        if (s.rover.speed > 4.5 && Math.abs(diff) > 0.3) want.delete('KeyW');
      }
      let stuck = false;
      if (driver === 'wall') {
        if (lastBody && moved < 0.03 && want.has('KeyW')) stuckPolls++; else stuckPolls = 0;
        stuck = stuckPolls > 12;
      } else {
        if (lastBody && moved < 0.03 && want.has('KeyW')) { stillSince ??= s.game_time_s; } else stillSince = null;
        stuck = stillSince !== null && s.game_time_s - stillSince >= 1.5;
      }
      lastBody = [bx, bz];
      if (stuck) {
        const st = { label, x: bx, z: bz, zone: s.rover.zone, yaw: s.rover.body_yaw, game: s.game_time_s };
        log(`stuck ${JSON.stringify(st)}, reversing`);
        appendFileSync(LOG, JSON.stringify({ event: 'stall', ...st }) + '\n');
        stalls.push(st);
        await setKeys(new Set(['KeyS', diff > 0 ? 'KeyD' : 'KeyA']));
        await ticks(1.2);
        await setKeys(new Set());
        await ticks(0.3);
        stuckPolls = 0;
        stillSince = null;
        continue;
      }
      if (driver === 'game') {
        const gas = new Set(want.has('KeyW') ? ['KeyW'] : []);
        const rate = 2.2 * Math.min(1, Math.max(0.2, Math.abs(s.rover.speed) / 2.5));
        if (Math.abs(diff) > 0.08) {
          await setKeys(new Set([...gas, diff > 0 ? 'KeyA' : 'KeyD']));
          await ticks(Math.min(0.25, Math.abs(diff) / rate));
        }
        await setKeys(gas);
        await ticks(0.12);
      } else {
        await setKeys(want);
        await sleep(120);
      }
    }
  }
  await setKeys(new Set());
}

await page.goto(url);
await boot();
await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, START]);
await page.reload();
await boot();
let s = await S();
log(`loaded: pos ${s.pos} rover ${s.rover.body} yaw ${s.rover.body_yaw} unlocked ${s.rover.unlocked}`);
// Board: aim at the seat point and press E (the explorer stands beside it).
for (let i = 0; i < 4 && !(await S()).rover.driving; i++) {
  const p = (await S()).points_screen.rover_01;
  await page.mouse.move(p[0], p[1]);
  await ticks(0.3);
  await page.keyboard.down('KeyE');
  await ticks(0.25);
  await page.keyboard.up('KeyE');
  await ticks(0.5);
}
s = await S();
log(`driving ${s.rover.driving}`);
if (driver === 'wall') {
  await drive(BACK, 'back to the bay');
} else {
  const d = makeDriver({ S, setKeys, ticks, log, onPoll: (st, dec) => {
    appendFileSync(LOG, JSON.stringify({ wall: Date.now() - t0, game: st.game_time_s, fps: st.fps,
      x: +st.rover.body[0].toFixed(3), z: +st.rover.body[2].toFixed(3), yaw: st.rover.body_yaw, speed: st.rover.speed,
      zone: st.rover.zone, target: dec.target, gas: dec.gas, turn: dec.turn, loads: st.rover.loads, unloads: st.rover.unloads }) + '\n');
  } });
  await d.drive(BACK, 'back to the bay');
  for (const st of d.stalls) { stalls.push(st); appendFileSync(LOG, JSON.stringify({ event: 'stall', ...st }) + '\n'); }
}
s = await S();
const inPassage = passage;
log(`end at ${s.rover.body} zone ${s.rover.zone}`);
log(`stalls ${JSON.stringify(stalls)}`);
log(`POND REPRO driver=${driver} passage_stalls=${stalls.filter(inPassage).length} total_stalls=${stalls.length} console_errors=${errors.length}`);
await browser.close();
