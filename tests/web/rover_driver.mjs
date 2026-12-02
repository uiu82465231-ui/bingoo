// Shared Rover driver for the Web suites (web_playthrough_rover.mjs and the
// short repro web_rover_pond_repro.mjs run the same code).
//
// Why it looks like this: at ~1 FPS (SwiftShader) every Playwright call
// (state read, key down/up) waits for a rendered frame, and a frame carries
// up to ~0.13 s of game time, so a key change lands 0.3-0.6 s of game time
// after the decision. The old wall-clock driver (120 ms pulses) held a turn
// that long past its target and, at 6-8 m/s, over-steered into the detour
// mouth by the pond and onto the bank. The 290e52c base build does the same
// with that driver (web_rover_pond_repro.mjs "wall", docs/ART-PAINTED-
// FOREST.md). This driver tolerates the lag the way a careful player drives
// a narrow passage:
//  - a waypoint counts as reached within 1.2 m, or once the rover has passed
//    it along the leg (no U-turn back to a point already behind);
//  - speed is held to 3 m/s in the pond corridor (x 8..24), and W is lifted
//    for turns sharper than 0.3 rad above 3 m/s;
//  - a sharp turn (> 0.6 rad off) is held and re-read every 0.2 s of game
//    time; near the heading a turn is a 0.1 s tap with a small dead band;
//  - a stall is "W held, no movement" for 1.5 s of game time; backing out
//    lasts 2 s of game time with the wheel turned toward the target.
// The no-stall check in the pond passage (inPassage) is unchanged.

export const inPassage = (st) => st.zone === 'passage' || (st.x > 8.5 && st.x < 19.5 && st.z > 2.0 && st.z < 7.0);
const CORRIDOR = (x) => x > 8 && x < 24;

// makeDriver({ S, setKeys, ticks, log, onPoll }) -> { drive, stalls, fps }
// S(): window.__starlit; setKeys(Set): hold exactly these keys; ticks(s):
// wait s seconds of game time; onPoll(state, decision): optional logger.
export function makeDriver({ S, setKeys, ticks, log, onPoll = null }) {
  const fps = [];
  const stalls = [];

  async function drive(points, label, timeoutMs = 1800000) {
    const end = Date.now() + timeoutMs;
    let still = null;
    for (let i = 0; i < points.length; i++) {
      const [x, z] = points[i];
      const prev = i > 0 ? points[i - 1] : null;
      while (Date.now() < end) {
        const s = await S();
        if (!s.rover.driving) { log(`not driving (${label})`); return false; }
        const [bx, , bz] = s.rover.body;
        const dx = x - bx, dz = z - bz;
        if (Math.hypot(dx, dz) < 1.2) break;
        if (prev && i < points.length - 1) {
          const lx = x - prev[0], lz = z - prev[1];
          if ((bx - x) * lx + (bz - z) * lz > 0) break;
        }
        let diff = Math.atan2(dx, dz) - s.rover.body_yaw;
        while (diff > Math.PI) diff -= 2 * Math.PI;
        while (diff < -Math.PI) diff += 2 * Math.PI;
        fps.push(s.fps);
        const cap = CORRIDOR(bx) ? 3.0 : 8.0;
        const gas = (Math.abs(diff) < 1.2 || s.rover.speed < 1.5) && s.rover.speed < cap
          && !(s.rover.speed > 3.0 && Math.abs(diff) > 0.3);
        const turn = Math.abs(diff) > 0.1 ? (diff > 0 ? 'KeyA' : 'KeyD') : null;
        if (onPoll) onPoll(s, { target: [x, z], diff, gas, turn });
        if (gas && still && Math.hypot(bx - still.x, bz - still.z) < 0.03) {
          if (s.game_time_s - still.t >= 1.5) {
            log(`drive ${label}: stuck at ${bx},${bz} zone ${s.rover.zone} yaw ${s.rover.body_yaw}, reversing`);
            stalls.push({ label, x: bx, z: bz, zone: s.rover.zone, yaw: s.rover.body_yaw });
            await setKeys(new Set(['KeyS', diff > 0 ? 'KeyD' : 'KeyA']));
            await ticks(2.0);
            await setKeys(new Set());
            await ticks(0.3);
            still = null;
            continue;
          }
        } else {
          still = gas ? { x: bx, z: bz, t: s.game_time_s } : null;
        }
        const keys = new Set(gas ? ['KeyW'] : []);
        if (turn && Math.abs(diff) > 0.6) {
          await setKeys(new Set([...keys, turn]));
          await ticks(0.2);
        } else if (turn) {
          await setKeys(new Set([...keys, turn]));
          await ticks(0.1);
          await setKeys(keys);
        } else {
          await setKeys(keys);
        }
      }
    }
    await setKeys(new Set());
    const [x, z] = points[points.length - 1];
    const s = await S();
    const ok = Math.hypot(x - s.rover.body[0], z - s.rover.body[2]) < 1.6;
    if (!ok) log(`drive ${label} ended at ${s.rover.body}`);
    return ok;
  }

  return { drive, stalls, fps };
}
