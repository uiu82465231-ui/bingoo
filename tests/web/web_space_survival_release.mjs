// Standard expedition through production input. The debug publication is read only.
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { mkdir } from 'node:fs/promises';
import { join } from 'node:path';
import { createGuard } from './qa_guard.mjs';

const { chromium } = createRequire(import.meta.url)('playwright');
const url = new URL(process.argv[2] ?? 'http://127.0.0.1:8801/index.html');
assert.equal(url.search, '', 'Standard QA requires the production URL without query switches');
const out = process.argv[3] ?? '.';
await mkdir(out, { recursive: true });
const browser = await chromium.launch({
  ...(process.env.CHROMIUM_EXECUTABLE_PATH ? { executablePath: process.env.CHROMIUM_EXECUTABLE_PATH } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage({ viewport: { width: 800, height: 600 } });
const guard = createGuard({ name: 'SPACE SURVIVAL RELEASE', pages: () => [page], budgetMs: 44 * 60000 });
const errors = [];
let checks = 0;
page.on('console', message => {
  const line = message.text();
  if (/SCRIPT ERROR|Parse Error|Unexpected runtime error/i.test(line) || message.type() === 'error') errors.push(line);
});
page.on('pageerror', error => errors.push(String(error)));

const state = () => page.evaluate(() => window.__starlit);
const press = key => page.keyboard.press(key, { delay: 160 });
const wait = (label, predicate, timeout = 35000, arg) => guard.wait(page, predicate, { label, timeout, arg });
const check = (condition, line) => {
  assert.ok(condition, line);
  checks++;
  console.log(`ok ${line}`);
};
const canvas = page.locator('canvas');
async function screenPoint(point, s = null) {
  s ??= await state();
  const rect = await canvas.boundingBox();
  const [width, height] = s.viewport_s15 ?? [rect.width, rect.height];
  return [rect.x + point[0] * rect.width / width, rect.y + point[1] * rect.height / height];
}
const shot = name => page.screenshot({ path: join(out, `${name}.png`) });
async function setLamp(enabled) {
  guard.step(enabled ? 'turn on the suit lamp' : 'turn off the suit lamp');
  for (let attempt = 0; attempt < 4; attempt++) {
    const s = await state();
    if (s.flashlight.on === enabled) return;
    assert.ok(!enabled || s.flashlight.charge > 0, 'the suit lamp has sufficient charge');
    await press('KeyF');
    await page.waitForFunction(t => window.__starlit.game_time_s > t, s.game_time_s + 0.3, { timeout: 18000 });
  }
  assert.equal((await state()).flashlight.on, enabled, 'suit lamp change reached the engine');
}
async function metrics(stage) {
  const s = await state();
  const [first, last] = await page.evaluate(() => new Promise(resolve => {
    requestAnimationFrame(start => requestAnimationFrame(() => requestAnimationFrame(end => resolve([start, end]))));
  }));
  const { frame_ms: simStepMs, ...counts } = s.performance_s15;
  console.log(`METRIC ${stage} ${JSON.stringify({
    fps: s.fps, frame_ms: (last - first) / 2, sim_step_ms: simStepMs, ...counts, oxygen: s.suit_oxygen, hp: s.hp,
  })}`);
}
const count = (s, item, storage = 'bag') => s[storage].filter(stack => stack.item_id === item)
  .reduce((total, stack) => total + stack.count, 0);
const readButton = (s, group, name) => ({
  title: s.title_s15.buttons,
  panel: s.phase4j_ui.comp_buttons,
  ending: s.finale_s15.buttons,
})[group][name];

async function click(group, name) {
  guard.step(`click ${name}`);
  for (let attempt = 0; attempt < 85; attempt++) {
    const s = await state();
    const point = readButton(s, group, name);
    if (point && !point[2] && point[0] > 0 && point[1] > 0) {
      const clip = group === 'title' && s.title_s15.scroll;
      if (clip && (point[1] < clip[1] + 6 || point[1] > clip[3] - 6)) {
        await page.mouse.move(...await screenPoint([(clip[0] + clip[2]) / 2, (clip[1] + clip[3]) / 2], s));
        await page.mouse.wheel(0, point[1] < clip[1] + 6 ? -240 : 240);
        await page.waitForTimeout(650);
        continue;
      }
      const [x, y] = await screenPoint(point, s);
      if (x > 0 && y > 0 && x < page.viewportSize().width && y < page.viewportSize().height) {
        await page.mouse.click(x, y, { delay: 200 });
        await page.waitForTimeout(450);
        return;
      }
    }
    await page.waitForTimeout(350);
  }
  const s = await state();
  throw new Error(`button unavailable: ${name} point=${JSON.stringify(readButton(s, group, name))} title=${JSON.stringify(s.title_s15)}`);
}

async function performAndObserve(label, input, applied, arg) {
  for (let attempt = 0; attempt < 3; attempt++) {
    if (await page.evaluate(applied, arg)) return;
    await input();
    guard.step(label);
    try {
      await page.waitForFunction(applied, arg, { timeout: 9000 });
      return;
    } catch (error) {
      if (error.name !== 'TimeoutError') throw error;
    }
  }
  const s = await state();
  throw new Error(`${label}: prompt=${s.prompt} toast=${s.toast} bag=${JSON.stringify(s.bag)}`);
}

async function stepMove(s, dx, dz, targetTolerance = 0.0) {
  const yaw = s.camera.yaw_deg * Math.PI / 180;
  const right = dx * Math.cos(yaw) - dz * Math.sin(yaw);
  const down = dx * Math.sin(yaw) + dz * Math.cos(yaw);
  const keys = [];
  if (Math.abs(right) > Math.abs(down) * 0.40) keys.push(right > 0 ? 'KeyD' : 'KeyA');
  if (Math.abs(down) > Math.abs(right) * 0.40) keys.push(down > 0 ? 'KeyS' : 'KeyW');
  const amount = Math.min(0.42, Math.max(0.07, (Math.hypot(dx, dz) - targetTolerance * 0.5) / 5.6));
  try {
    await Promise.all(keys.map(key => page.keyboard.down(key)));
    await page.waitForFunction(target => window.__starlit.game_time_s >= target || window.__starlit.dying,
      s.game_time_s + amount, { timeout: 12000 });
  } finally {
    await Promise.all(keys.map(key => page.keyboard.up(key)));
  }
}
async function walk(x, z, tolerance = 0.55, maxSteps = 95) {
  guard.step(`walk to ${x}, ${z}`);
  const initial = await state();
  console.log(`WALK ${x},${z} from ${initial.pos} HP=${initial.hp} O2=${initial.suit_oxygen.toFixed(1)} lamp=${initial.flashlight.on ? initial.flashlight.charge : 'off'}`);
  let best = Infinity;
  let stalled = 0;
  let recoveries = 0;
  for (let step = 0; step < maxSteps; step++) {
    const s = await state();
    if (s.dying || s.expedition_survival.deaths !== 0) {
      throw new Error(`suit failure at ${s.pos}, O2=${s.suit_oxygen.toFixed(1)} lamp=${JSON.stringify(s.flashlight)} last hit=${s.expedition_survival.last_hit_from}`);
    }
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const distance = Math.hypot(dx, dz);
    if (step > 0 && step % 12 === 0) console.log(`WALK TRACE ${x},${z} pos=${s.pos} fps=${s.fps} locked=${s.input_diag.gameplay_blocked}`);
    if (distance <= tolerance) return;
    if (distance < best - 0.08) {
      stalled = 0;
      best = distance;
    } else {
      stalled++;
    }
    if (stalled >= 4) {
      const side = recoveries % 2 === 0 ? 1 : -1;
      recoveries++;
      const backward = recoveries % 3 === 0 ? 0.8 : 0.25;
      await stepMove(s, (-dz * side - dx * backward) / distance, (dx * side - dz * backward) / distance);
      stalled = 0;
      best = Infinity;
    } else {
      await stepMove(s, dx, dz, tolerance);
    }
    // Read the explorer after key-up has reached the engine before choosing the next steering input.
    const releasedAt = distance < 2.0 ? (await state()).game_time_s : s.game_time_s + 0.12;
    await page.waitForFunction(t => window.__starlit.game_time_s > t, releasedAt, { timeout: 12000 });
  }
  throw new Error(`walk stalled at ${(await state()).pos} toward ${x}, ${z}`);
}

async function route(points) {
  for (const [x, z, tolerance] of points) await walk(x, z, tolerance);
}

async function interact(id, tolerance = 0.64) {
  const initial = await state();
  const p = initial.points[id];
  assert.ok(p, `missing interactable ${id}`);
  const station = id.startsWith('habitat_') && !id.startsWith('habitat_plot_');
  if (initial.interact_diag.selected !== id) await walk(p[0], p[2], station ? 0.32 : tolerance);
  guard.step(`interact with ${id}`);
  for (let attempt = 0; attempt < 12; attempt++) {
    const s = await state();
    if (s.interact_diag.selected === id) {
      await press('KeyE');
      await page.waitForTimeout(310);
      return;
    }
    const target = s.points_screen[id];
    if (id.startsWith('cyan_landing') && attempt === 0) {
      await page.mouse.click(...await screenPoint(target, s), { button: 'right', delay: 180 });
    }
    // The prompt follows aim as well as distance. Sweep from the prop through its floor contact.
    const offset = [0, 10, 20, 28][attempt % 4];
    await page.mouse.move(...await screenPoint([target[0], target[1] + offset], s));
    if (station && attempt === 5 && Math.hypot(s.pos[0] - p[0], s.pos[2] - p[2]) > 0.26) {
      await walk(p[0], p[2], 0.25, 18);
      guard.step(`interact with ${id}`);
    }
    await page.waitForFunction(t => window.__starlit.game_time_s > t, s.game_time_s, { timeout: 12000 });
  }
  throw new Error(`prompt ${id} unavailable: ${(await state()).prompt}`);
}

async function saveReload() {
  await press('KeyK');
  await wait('write SaveV3', () => {
    const raw = localStorage.getItem('STARLiT/user://starlit_1b_save.json');
    return raw && JSON.parse(raw).habitat_s14;
  });
  await wait('manual save confirmation', () => window.__starlit?.toast.includes('Game saved'));
  await page.reload();
  await wait('title loaded after browser reload', () => window.__starlit?.title_s15?.open, 180000);
  await click('title', 'Btn_title_continue');
  await wait('Continue loaded the Standard expedition', () => !window.__starlit.title_s15.open && !!window.__starlit.habitat_s14.version);
}

const center = [16.0, 11.85];
const outside = [15.04, 9.63, 0.36];
const airlock = [15.49, 10.67, 0.35];

async function enterHabitat() {
  if ((await state()).home_s11.inside) return;
  for (let attempt = 0; attempt < 3; attempt++) {
    if (attempt > 0) await walk(14.42, 9.18, 0.48);
    await walk(...outside);
    try {
      await walk(...airlock, 22);
      await walk(...center, 0.56, 22);
      if ((await state()).home_s11.inside) return;
    } catch (error) {
      if (!String(error.message).startsWith('walk stalled')) throw error;
    }
  }
  throw new Error('could not cross the marked habitat airlock');
}

async function exitHabitat() {
  await walk(...airlock);
  await walk(...outside);
  check(!(await state()).home_s11.inside, 'leave through the physical airlock');
}
const plot = 'habitat_plot_a';
const caveRoute = [[5.1, 10.8], [8.9, 11.6], [12.4, 11.9], [12.4, 8.15], [14.7, 8.15]];
const arenas = {
  vespara: [-14.4, -12.4, -6.4, -5.8],
  kryolith: [44.5, -16.5, 59.5, -5.5],
  neravoss: [45.0, -47.0, 59.0, -38.0],
};

function dangerous(shape, x, z, buffer = 0) {
  const [cx, cz] = shape.c ?? shape.o;
  const dx = x - cx;
  const dz = z - cz;
  const r = Math.hypot(dx, dz);
  if (shape.type === 'circle') return r <= shape.r + buffer;
  if (shape.type === 'ring') return r >= shape.r0 - buffer && r <= shape.r1 + buffer;
  const dot = dx * shape.dir[0] + dz * shape.dir[1];
  if (shape.type === 'fan') return r <= shape.r + buffer && dot >= r * Math.cos(shape.half + buffer * 0.15);
  return dot >= -0.6 - buffer && dot <= shape.len + buffer
    && Math.abs(dx * shape.dir[1] - dz * shape.dir[0]) <= shape.hw + buffer;
}

async function fight(gid, part) {
  guard.step(`fight ${gid}`);
  let watched = false;
  let recovered = false;
  let fighting = false;
  const start = Date.now();
  try {
    while (Date.now() - start < 200000) {
      const s = await state();
      if (s.guardians.records[gid].defeated) break;
      const boss = s.boss_rt[gid];
      assert.ok(boss && !s.dying && s.expedition_survival.deaths === 0,
        `${gid} is active and astronaut alive`);
      if (!watched && boss.state === 'telegraph' && boss.danger.length) {
        watched = true;
        console.log(`TELEGRAPH ${gid} at ${s.pos} HP=${s.hp} O2=${s.suit_oxygen.toFixed(1)} ${JSON.stringify(s.performance_s15)}`);
      }
      recovered ||= boss.weak;
      const [x, , z] = s.pos;
      const [bx, , bz] = boss.pos;
      const [left, top, right, bottom] = arenas[gid];
      const zones = boss.danger.map(zone => zone.shape);
      const safe = (tx, tz, buffer) => !zones.some(zone => dangerous(zone, tx, tz, buffer));
      let movement = null;
      if (!safe(x, z, 0.15)) {
        const options = [];
        for (const d of [1.5, 2.3, 3.1, 4.0]) {
          for (let i = 0; i < 12; i++) {
            const tx = x + Math.cos(i * Math.PI / 6) * d;
            const tz = z + Math.sin(i * Math.PI / 6) * d;
            if (tx > left + 0.35 && tx < right - 0.35 && tz > top + 0.35 && tz < bottom - 0.35 && safe(tx, tz, 0.28)) {
              options.push([d + Math.hypot(tx - bx, tz - bz) * 0.24, tx - x, tz - z]);
            }
          }
        }
        options.sort((a, b) => a[0] - b[0]);
        movement = options[0]?.slice(1);
      } else if (Math.hypot(bx - x, bz - z) > 4.6) {
        movement = [(left + right) * 0.5 - x, (top + bottom) * 0.5 - z];
      }
      if (movement && Math.hypot(...movement) > 0.5) {
        if (fighting) await page.mouse.up();
        fighting = false;
        await stepMove(s, ...movement);
      } else {
        await page.mouse.move(...await screenPoint(boss.screen, s));
        if (!fighting && watched && recovered && boss.attack_seq > 1) {
          await page.mouse.down();
          fighting = true;
        }
        await page.waitForTimeout(230);
      }
    }
  } finally {
    if (fighting) await page.mouse.up();
  }
  const s = await state();
  check(s.guardians.records[gid].defeated && watched && recovered,
    `${gid} real combat, telegraph and recovery (defeat=${s.guardians.records[gid].defeated}, telegraph=${watched}, recovery=${recovered})`);
  await interact(gid);
  await wait(`engine records the ${part} claim`, item => window.__starlit.locker.some(stack => stack.item_id === item),
    25000, part);
  check(count(await state(), part, 'locker') === 1, `${part} awarded through the live pedestal`);
  await metrics(gid);
  await shot(`claim-${gid}`);
}

await guard.run(async () => {
  await page.goto(url.href);
  await wait('production title menu', () => window.__starlit?.title_s15?.open, 180000);
  const build = await page.evaluate(async () => (await fetch('build-info.json')).json());
  const s0 = await state();
  check(s0.build_sha === build.sha && (!process.env.GITHUB_SHA || build.sha === process.env.GITHUB_SHA), 'served build SHA matches the running artifact');
  if ((await state()).presentation_4u.graphics_preset !== 'low') {
    await click('title', 'Btn_title_settings');
    await wait('graphics settings opened', () => window.__starlit.title_s15.screen === 'settings', 90000);
    for (let i = 0; i < 3; i++) {
      const before = (await state()).presentation_4u.graphics_preset;
      await click('title', 'Title_set_gfx');
      await wait('apply graphics preset', previous => window.__starlit.presentation_4u.graphics_preset !== previous, 90000, before);
      if ((await state()).presentation_4u.graphics_preset === 'low') break;
    }
    const view = await canvas.boundingBox();
    await page.mouse.move(view.x + view.width * 0.5, view.y + view.height * 0.55);
    await page.mouse.wheel(0, 1650);
    await click('title', 'Title_set_back');
    await wait('back to the title screen', () => window.__starlit.title_s15.screen === 'main', 90000);
    await page.mouse.wheel(0, -1650);
  }
  const renderer = await canvas.evaluate(element => {
    const gl = element.getContext('webgl2');
    const info = gl?.getExtension('WEBGL_debug_renderer_info');
    return info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : gl?.getParameter(gl.RENDERER);
  });
  console.log(`RENDER ${renderer} preset=${(await state()).presentation_4u.graphics_preset}`);
  await click('title', 'Btn_title_new_world');
  await wait('new world options rendered', () => window.__starlit.title_s15.screen === 'new_world');
  await click('title', 'Title_launch');
  await wait('fresh Standard game', () => !window.__starlit.title_s15.open && window.__starlit.habitat_s14.version === 1, 90000);
  check((await state()).enemy_ai && !(await state()).bag.length, 'Standard New Game starts without grants or enemy switches');
  await metrics('landing');
  await shot('new-standard-world');
  await interact('pet_pad', 0.65);
  await wait('Lumen follows from the ship', () => window.__starlit.pet === 'following', 45000);
  await route([[0, 14.0], [0, 12.6], [0, 9.6]]);
  for (const id of ['cyan_landing_a', 'cyan_landing_b']) {
    for (let cycle = 0; cycle < 2; cycle++) {
      const before = count(await state(), 'ore_cyan');
      await interact(id, 1.22);
      await wait(`mine ${id}`, n => window.__starlit.bag.some(stack => stack.item_id === 'ore_cyan' && stack.count > n), 45000, before);
    }
  }
  await route(caveRoute);
  await enterHabitat();
  await interact('habitat_generator');
  check((await state()).habitat_s14.repaired, 'repair the habitat with mined ore');
  await press('KeyC');
  await wait('produce raw water', () => window.__starlit.bag.some(stack => stack.item_id === 'water_raw'));
  const charge = (await state()).flashlight.charge;
  await interact('habitat_charger');
  await wait('suit charged', before => window.__starlit.flashlight.charge >= 39 && window.__starlit.flashlight.charge > before, 45000, charge);
  check((await state()).suit_oxygen >= 96, 'recover O2 and suit power inside the dome');
  await interact('habitat_fabricator');
  await performAndObserve('commission hydroponics with the live button',
    () => click('panel', 'Act_commission_hydroponics'), () => window.__starlit.habitat_s14.planters_online);
  await performAndObserve('fabricate one O2 Algae Culture',
    () => click('panel', 'Act_craft_algae_culture'),
    () => window.__starlit.bag.some(stack => stack.item_id === 'seed_glowroot' && stack.count === 1));
  check(count(await state(), 'seed_glowroot') === 1, 'fabricate the culture before leaving the habitat');
  await press('Escape');
  await wait('close the Fabricator before planting', () => !window.__starlit.phase4j_ui.open);
  await exitHabitat();
  await route([[14.7, 8.15], [12.4, 8.15], [12.4, 11.8]]);
  await performAndObserve('plant the O2 Algae Culture', () => interact(plot),
    () => window.__starlit.prompt.includes('Feed O2 Algae'));
  await performAndObserve('water the O2 Algae Culture', () => interact(plot),
    () => window.__starlit.prompt.includes('O2 Algae') && window.__starlit.prompt.includes('· Powered'));
  await wait('live hydroponics growth', () => window.__starlit.prompt.includes('Harvest'), 360000);
  await interact(plot);
  check(count(await state(), 'glowroot') >= 2, 'grow and harvest O2 Algae');
  await metrics('hydroponics');
  await shot('hydroponics');
  await route([[12.4, 11.8], [12.4, 8.15], [14.7, 8.15]]);
  await enterHabitat();
  await interact('habitat_fabricator');
  await performAndObserve('fabricate one Oxygen Capsule', () => click('panel', 'Act_craft_oxygen_capsule'),
    () => window.__starlit.bag.some(stack => stack.item_id === 'oxygen_capsule' && stack.count === 1));
  check(count(await state(), 'oxygen_capsule') > 0, 'fabricate an Oxygen Capsule from the live harvest');
  await press('Escape');
  await exitHabitat();

  await route([[14.7, 8.15], [12.4, 8.15], [12.4, 11.9], [8.9, 11.6], [5.1, 10.8], [0, 9.6],
    [-3, 5], [-6.5, 3], [-6.5, 0.1]]);
  await wait('Lumen opens the old shortcut through the grove', () => window.__starlit.shortcut_open, 60000);
  check((await state()).pet === 'following', "use Lumen's shorter route into Xenogrove");
  await wait('observe EVA oxygen drain', () => window.__starlit.suit_oxygen < 98, 90000);
  const oxygen = (await state()).suit_oxygen;
  await press('KeyN');
  await wait('use Oxygen Capsule in EVA', before => window.__starlit.suit_oxygen > before
    && !window.__starlit.bag.some(stack => stack.item_id === 'oxygen_capsule'), 60000, oxygen);
  check((await state()).suit_oxygen > oxygen, 'use the crafted capsule away from the habitat refill radius');

  await route([[-6.5, -4], [-6.5, -6.7], [-9.5, -7]]);
  await fight('vespara', 'life_support_regulator');
  await saveReload();
  check(count(await state(), 'life_support_regulator', 'locker') === 1, 'save and browser reload preserve the first genuine claim');
  await route([[-6.5, -6.7], [-6.5, -4], [-6.5, 3], [-3, 5], [0, 9.6], [0, 12.6], [0, 14.0]]);
  await wait('recover oxygen on the crash ship between expeditions',
    () => window.__starlit.location === 'ship' && window.__starlit.suit_oxygen >= 97, 90000);
  await route([[0, 12.6], [0, 9.6], [1.5, 8], [3, 8], [5.5, 5.5], [6.5, 5.5], [7.5, 6.5],
    [8, 6], [13, 6], [13.5, 5.5], [16.5, 5], [17.5, 4],
    [22, 4.5], [30, 4], [30.5, 3.5], [33, 3.5], [33.5, 3], [33.5, -18], [33, -20.5],
    [34, -21], [36, -21], [36.5, -21.5], [40.5, -21.5], [41, -20.5], [42, -20.5], [43, -19.5],
    [51.8, -19.5], [51.8, -15.1]]);
  await setLamp(true);
  await fight('kryolith', 'quantum_nav_core');
  if ((await state()).flashlight.on) await setLamp(false);
  await route([[51.8, -15.1], [51.8, -19.3], [52, -22.7]]);
  await press('KeyV');
  await wait('dive at the Alien Sea pool', () => window.__starlit.uw.diving);
  await wait('reef refuge replenishes O2 and integrity', () => window.__starlit.suit_oxygen >= 97 && window.__starlit.hp >= 4, 90000);
  await walk(52, -39.2);
  await fight('neravoss', 'thruster_core');
  await press('KeyV');
  await wait('surface from Alien Sea', () => !window.__starlit.uw.diving);
  await route([[43, -23], [42.5, -22.5], [41.5, -22.5], [40.5, -21.5], [36.5, -21.5], [36, -21],
    [33.5, -21], [33, -20.5], [33, -8.5], [33.5, -8], [33.5, 3.5], [30, 4], [22, 4.5],
    [17.5, 4], [16.5, 5], [13.5, 5.5], [8, 6], [7.5, 6.5], [7.5, 8.5], [9.5, 8.5],
    [10, 8], [14.7, 8.15]]);
  await enterHabitat();
  await interact('habitat_ship_console');
  let installed = 0;
  for (const part of ['thruster_core', 'life_support_regulator', 'quantum_nav_core']) {
    await click('panel', `Act_install_${part}`);
    installed++;
    await wait(`engine installs ${part}`, item => window.__starlit.habitat_s14.installed.includes(item), 25000, part);
    const s = await state();
    check(s.habitat_s14.installed.length === installed && s.space_s13.fitted_bays.includes(part)
      && count(s, part, 'locker') === 0, `installation ${installed}/3 consumes a part and lights its bay`);
    check(Boolean(s.phase4j_ui.comp_buttons.Act_launch_checks) === (installed === 3), `launch checks require 3/3 at ${installed}/3`);
  }
  await shot('ship-repaired-800x600');
  for (const [width, height] of [[1280, 720], [1920, 1080]]) {
    await page.setViewportSize({ width, height });
    await page.waitForTimeout(2800);
    const layout = await state();
    const point = layout.phase4j_ui.comp_buttons.Act_launch_checks;
    const [x, y] = await screenPoint(point, layout);
    check(x > 0 && x < width && y > 0 && y < height, `Ship Console launch control fits ${width}×${height}`);
    await shot(`ship-repaired-${width}x${height}`);
  }
  await page.setViewportSize({ width: 800, height: 600 });
  await page.waitForTimeout(2300);
  await click('panel', 'Act_launch_checks');
  check(!(await state()).finale_s15.active, 'launch checks wait for explicit confirmation');
  await click('panel', 'Act_confirm_launch');
  await wait('engine launch cinematic', () => window.__starlit.finale_s15.active && !window.__starlit.finale_s15.ending, 90000);
  await wait('exterior ignition shot', () => window.__starlit.finale_s15.elapsed >= 9.0, 90000);
  await metrics('finale');
  await shot('launch');
  await wait('expedition complete and saved', () => window.__starlit.finale_s15.ending && window.__starlit.finale_s15.persisted, 150000);
  await shot('ending');
  const ending = await state();
  check(ending.habitat_s14.expedition_complete, 'actual finale completes and saves the expedition');
  await click('ending', 'ContinueWorld');
  await wait('Continue World returns control', () => !window.__starlit.finale_s15.active && !window.__starlit.input_diag.gameplay_blocked);
  await saveReload();
  check((await state()).habitat_s14.expedition_complete && !(await state()).finale_s15.active, 'completed Continue World survives browser reload');
  check(errors.length === 0, `no runtime errors: ${errors.slice(0, 4).join(' | ')}`);
  console.log(`STANDARD EXPEDITION COMPLETE checks=${checks}`);
});
await guard.finish(browser);
