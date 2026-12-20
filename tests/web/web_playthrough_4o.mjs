// Phase 4O Web Playthrough QA (QA-J: alien civilization first loop), real keys and mouse only.
// Committed fixtures place the explorer at the start of each stage; every action under
// test is a key press or a click (the test only READS window.__starlit).
//  Part A — tests/fixtures/saves/save_v3_4o_loop.json (explorer at (34.5, 0, 5) by the
//  Frontier Gate, 3 Alien wood, First Contact open, seed 40291, calm morning):
//    1. Walk past the gate, RMB lock the Alien wood tree, [E] cut (+1 wood = 4)
//    2. Walk into Verdari Grove (discovered on the HUD)
//    3. [E] talk to Elder Thal: click Turn in (First Contact), click Accept (Mending the Longhouse)
//    4. Click Turn in (4 Alien wood delivered) -> Star Credits
//    5. [E] talk to Mira Sel -> click Trade -> click Buy (credits down, bag up)
//    6. Walk to the Sanctuary of Lost Roots gate, [E] enter (standing on the zone floor)
//    7. [E] rotate the mirrors until the light reaches the receiver
//    8. RMB lock + LMB fire on the Ancient Defender until it falls
//    9. Walk the pressure plates in the order shown
//   10. [E] open the chest (paid once), walk back, [E] leave by the portal
//   11. [K] save, reload: credits, quests, cleared site and bag persist
//  Part B — tests/fixtures/saves/save_v3_4o_defense.json (base at (5, 0, 8), The Ashen
//  Threat accepted, a charged power unit, turret materials in the locker, 2 ammo packs):
//   12. [B], [9] to the Defense category, Tab to the Pulse Turret, mouse aim, LMB place
//   13. [E] loads ammo
//   14. The raid starts by itself (warning on the HUD); RMB + LMB with the turret firing
//   14b. Real [K] mid-raid + page reload: ASSAULT again with the same raider HP
//   15. Raid won; [K] save + reload: one win record, turret kept, quest progress kept
//   16. Zero console/page errors
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8793/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIX_LOOP = new URL('../fixtures/saves/save_v3_4o_loop.json', import.meta.url);
const FIX_DEF = new URL('../fixtures/saves/save_v3_4o_defense.json', import.meta.url);
const SANCTUARY = 'sanctuary_lost_roots';
const errors = [];
let failed = 0;
let total = 0;
const check = (ok, name, detail = '') => {
  total++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
const findBrowser = () => [
  process.env.CHROMIUM_EXECUTABLE_PATH,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
].filter(Boolean).find((p) => existsSync(p));

const browser = await chromium.launch({
  ...(findBrowser() ? { executablePath: findBrowser() } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const S = (page) => page.evaluate(() => window.__starlit);
const waitFor = async (page, fn, arg, timeout = 15000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try { if (await page.evaluate(fn, arg)) return true; } catch { /* not yet */ }
    await page.waitForTimeout(350);
  }
  return false;
};
const ready = () => !!window.__starlit && !!window.__starlit.civ_4o && window.__starlit.civ_4o.credits !== undefined;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const loadFixture = async (page, file) => {
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, readFileSync(file, 'utf8')]);
  await reloadAt(page);
};
const dist2 = (s, x, z) => Math.hypot(x - s.pos[0], z - s.pos[2]);
// Real WASD towards (x, z); on a stall it sidesteps (same idea as the headless _walk_to).
const walkTo = async (page, x, z, tol = 0.7, steps = 110, reached = null) => {
  let last = null;
  let stall = 0;
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const d = Math.hypot(dx, dz);
    if (d < tol || reached?.(s)) return true;
    if (last && Math.hypot(s.pos[0] - last[0], s.pos[2] - last[2]) < 0.05) stall++;
    else stall = 0;
    last = s.pos;
    if (stall >= 3) {
      const side = (i % 2 === 0) ? 1 : -1;
      await walkStep(page, -dz / d * 1.5 * side, dx / d * 1.5 * side);
      stall = 0;
      continue;
    }
    const k = d > 0.01 ? Math.max(1, 1.7 / d) : 1;
    await walkStep(page, dx * k, dz * k);
    await page.waitForTimeout(100);
  }
  const s = await S(page);
  return dist2(s, x, z) < tol || Boolean(reached?.(s));
};
const walkPath = async (page, pts, tol = 0.7) => {
  for (const [x, z, t] of pts) {
    if (!await walkTo(page, x, z, t ?? tol)) return false;
  }
  return true;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const civ = (s) => s.civ_4o ?? {};
const qst = (s, id) => (civ(s).quests?.[id] ?? [''])[0];
const dlg = (s) => civ(s).dialogue ?? {};
// Stable screen point: two reads 400 ms apart within 3 px (the camera eases after a walk).
const steadyPoint = async (page, read) => {
  for (let j = 0; j < 14; j++) {
    const a = read(await S(page));
    await page.waitForTimeout(400);
    const b = read(await S(page));
    if (a && b && a.length >= 2 && Math.hypot(a[0] - b[0], a[1] - b[1]) < 3) return b;
  }
  return null;
};
const clickButton = async (page, name, timeout = 8000) => {
  const ok = await waitFor(page, (n) => !!(window.__starlit.civ_4o.dialogue.buttons ?? {})[n]?.[2], name, timeout);
  if (!ok) return false;
  const before = await page.evaluate(() => { const d = window.__starlit.civ_4o.dialogue; return JSON.stringify([d.open, d.view, d.msg, Object.keys(d.buttons ?? {})]); });
  const b = dlg(await S(page)).buttons[name];
  await page.mouse.click(b[0], b[1]);
  // The click is handled on a later frame (seconds on a slow runner): wait for the window to change.
  await waitFor(page, (prev) => { const d = window.__starlit.civ_4o.dialogue; return JSON.stringify([d.open, d.view, d.msg, Object.keys(d.buttons ?? {})]) !== prev; }, before, 10000);
  await page.waitForTimeout(300);
  return true;
};
// Walk next to an NPC and press E once its talk prompt shows; true when its dialogue opened.
// The NPC may stand by a wall (Thal is just south of the Root Longhouse), so the approach tries
// the open sides one by one instead of the straight line from the explorer.
const talkTo = async (page, nid, label) => {
  const sides = [[0, 1.2], [1.2, 0], [-1.2, 0], [0, -1.2], [0.9, 0.9], [-0.9, 0.9]];
  for (const [ox, oz] of sides) {
    const s = await S(page);
    const p = s.points?.[nid];
    if (!p) return false;
    await walkTo(page, p[0] + ox, p[2] + oz, 0.45, 70);
    if (!await waitFor(page, (l) => (window.__starlit.prompt ?? '').includes(l), label, 2500)) continue;
    await page.keyboard.press('KeyE');
    if (await waitFor(page, (n) => window.__starlit.civ_4o.dialogue.open && window.__starlit.civ_4o.dialogue.npc === n, nid, 6000)) return true;
    await page.keyboard.press('Escape');
    await page.waitForTimeout(500);
  }
  return false;
};
const closeDialogue = async (page) => {
  for (let i = 0; i < 3 && dlg(await S(page)).open; i++) {
    await page.keyboard.press('Escape');
    await waitFor(page, () => !window.__starlit.civ_4o.dialogue.open, null, 3000);
  }
};
// RMB lock onto a target by its live screen point, hold LMB, and step out of telegraphed
// attacks like a player (the 0.7 s ring / line warning). enemyOf(s) -> enemy debug or undefined.
const fight = async (page, enemyOf, wallMs = 240000) => {
  const end = Date.now() + wallMs;
  let locked = false;
  let hits = 0;
  let firing = false;
  let lastHp = null;
  const stopFire = async () => { if (firing) { await page.mouse.up({ button: 'left' }); firing = false; } };
  // State-synchronised wait: instead of one blind sleep (a telegraph is only 0.8-0.9 s long and a slow runner
  // stretches every sleep), poll the enemy every ~60 ms and return early the moment a telegraph on us starts,
  // so the step-out at the top of the loop always gets its turn.
  const waitWatching = async (ms) => {
    const until = Date.now() + ms;
    while (Date.now() < until) {
      await page.waitForTimeout(60);
      const s2 = await S(page);
      const e2 = enemyOf(s2);
      if (!e2 || e2.hp <= 0 || s2.hp <= 0 || s2.dying) return;
      if (e2.state === 'TELEGRAPH' && Math.hypot(s2.pos[0] - e2.pos[0], s2.pos[2] - e2.pos[1]) < 4.5) return;
    }
  };
  try {
    while (Date.now() < end) {
      const s = await S(page);
      const e = enemyOf(s);
      if (!e || e.hp <= 0) return { locked, hits, dead: true };
      if (s.hp <= 0 || s.dying) return { locked, hits, dead: false, died: true };
      if (lastHp !== null && e.hp < lastHp) hits++;
      lastHp = e.hp;
      const dx = s.pos[0] - e.pos[0];
      const dz = s.pos[2] - e.pos[1];
      const d = Math.max(0.01, Math.hypot(dx, dz));
      if (e.state === 'TELEGRAPH' && d < 4.5) {
        // Step out of the telegraphed ring / line first (locked or not).
        await walkStep(page, dx / d * 3.0, dz / d * 3.0);
        continue;
      }
      if (s.locked_target !== e.name) {
        await stopFire();
        // A moving target: two reads 150 ms apart, aim where it will be (a player leads too).
        const a = enemyOf(await S(page))?.screen;
        await page.waitForTimeout(150);
        const b = enemyOf(await S(page))?.screen;
        if (a && b) {
          const px = Math.round(b[0] + (b[0] - a[0]));
          const py = Math.round(b[1] + (b[1] - a[1]));
          if (px > 4 && px < 1276 && py > 4 && py < 716) await page.mouse.click(px, py, { button: 'right' });
          else if (process.env.QAJ_VERBOSE) console.log(`  fight: target off screen at ${b}`);
        }
        await waitWatching(400);
        continue;
      }
      locked = true;
      if (process.env.QAJ_VERBOSE) console.log(`  fight: me hp ${s.hp} pos ${s.pos} target ${e.name} hp ${e.hp} ${e.state}`);
      if (!firing) {
        await page.mouse.move(1100, 620);
        await page.mouse.down({ button: 'left' });
        firing = true;
      }
      await waitWatching(250);
    }
  } finally {
    await stopFire();
  }
  return { locked, hits, dead: false };
};
// Real [K], then wait until the save is really in localStorage (a slow runner can take seconds;
// reading too early returns the previous autosave). game_time_ms moves, so a new save always differs.
const saveK = async (page) => {
  const before = await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY);
  await page.keyboard.press('KeyK');
  const ok = await waitFor(page, ([k, b]) => localStorage.getItem(k) !== b, [SAVE_KEY, before], 30000);
  if (!ok) console.log('  note: [K] did not change the stored save within 30 s');
  await page.waitForTimeout(300);
  return ok;
};
const shot = async (page, name) => page.screenshot({ path: `${outDir}/web_4o_${name}.png` });

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  if (process.env.QAJ_CPU_THROTTLE) {   // debugging aid: emulate a slow runner (e.g. 4 = four times slower)
    const cdp = await context.newCDPSession(page);
    await cdp.send('Emulation.setCPUThrottlingRate', { rate: Number(process.env.QAJ_CPU_THROTTLE) });
  }
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);

  const PART = process.env.QAJ_PART ?? 'AB';   // AB (CI), or A / B alone while debugging
  // ------------------------------------------------------------------ Part A
  if (PART.includes('A')) {
  await loadFixture(page, FIX_LOOP);
  const s0 = await S(page);
  check(dist2(s0, 34.5, 5) < 1.2 && bagCount(s0, 'alien_wood') === 3 && s0.frontier?.world_seed === 40291,
    '4O loop fixture loads on Web (explorer by the Frontier Gate, 3 Alien wood, seed 40291)', `pos=${s0.pos} wood=${bagCount(s0, 'alien_wood')} seed=${s0.frontier?.world_seed}`);
  const cr0 = civ(s0).credits;

  // 1. Past the gate to the Alien wood tree; RMB lock + E.
  // West of the tree (39.7, 8.8), clear of its trunk.
  let ok1 = await walkPath(page, [[36.5, 6.0], [38.1, 8.8, 0.6]]);
  let cutLock = false;
  for (let i = 0; i < 3 && !cutLock; i++) {
    const sp = await steadyPoint(page, (s) => s.points_screen?.fh_0_0_0);
    if (sp) await page.mouse.click(sp[0], sp[1], { button: 'right' });
    cutLock = await waitFor(page, () => /Alien Wood|Alien wood|Cut/i.test(window.__starlit.prompt ?? ''), null, 3000);
  }
  await page.keyboard.press('KeyE');
  await waitFor(page, () => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'alien_wood').reduce((a, x) => a + x.count, 0) >= 4, null, 20000);
  const s1 = await S(page);
  check(ok1 && bagCount(s1, 'alien_wood') === 4, 'past the gate: RMB lock + [E] cuts the Alien wood tree (3 -> 4 wood)', `pos=${s1.pos} prompt=${s1.prompt} wood=${bagCount(s1, 'alien_wood')}`);
  await shot(page, '01_wood');

  // 2. Into Verdari Grove.
  const ok2 = await walkPath(page, [[42.0, 12.0], [44.0, 14.6], [44.0, 17.0]]);
  await waitFor(page, () => (window.__starlit.civ_4o.settlements.discovered ?? []).includes('verdari_grove'), null, 8000);
  const s2 = await S(page);
  check(ok2 && (civ(s2).settlements.discovered ?? []).includes('verdari_grove') && civ(s2).settlements.inside === 'verdari_grove',
    'walked into Verdari Grove: discovered and inside', `pos=${s2.pos} inside=${civ(s2).settlements.inside} toast=${s2.toast}`);
  await shot(page, '02_verdari');

  // 3-4. Thal: talking completes First Contact (main steps pay out on completion), then
  // accept + turn in Mending the Longhouse with real clicks.
  const talked = await talkTo(page, 'thal_verdane', 'Thal');
  await waitFor(page, () => (window.__starlit.civ_4o.quests.main_02_first_contact ?? [''])[0] === 'CLAIMED', null, 6000);
  const s3a = await S(page);
  check(talked && qst(s3a, 'main_02_first_contact') === 'CLAIMED' && civ(s3a).credits === cr0 + 30,
    'real [E] talk to Thal: First Contact completes and pays +30', `dlg=${JSON.stringify(Object.keys(dlg(s3a).buttons ?? {}))} q=${qst(s3a, 'main_02_first_contact')} cr ${cr0}->${civ(s3a).credits}`);
  const acc = await clickButton(page, 'Quest_accept_vq_wood_roof');
  const s3b = await S(page);
  check(acc && ['ACCEPTED', 'COMPLETED'].includes(qst(s3b, 'vq_wood_roof')), 'click Accept: Mending the Longhouse accepted', `q=${qst(s3b, 'vq_wood_roof')}`);
  await shot(page, '03_thal');
  let turned = await clickButton(page, 'Quest_claim_vq_wood_roof', 5000);
  if (!turned) {
    await closeDialogue(page);
    if (await talkTo(page, 'thal_verdane', 'Thal')) turned = await clickButton(page, 'Quest_claim_vq_wood_roof');
  }
  const s4 = await S(page);
  check(turned && qst(s4, 'vq_wood_roof') === 'CLAIMED' && bagCount(s4, 'alien_wood') === 0 && civ(s4).credits === civ(s3b).credits + 35,
    'click Turn in: 4 Alien wood delivered, +35 Star Credits', `q=${qst(s4, 'vq_wood_roof')} wood=${bagCount(s4, 'alien_wood')} cr=${civ(s4).credits}`);
  await closeDialogue(page);

  // 5. Mira: Trade -> Buy.
  const credBuy = civ(await S(page)).credits;
  const metMira = await talkTo(page, 'mira_sel', 'Mira');
  const toTrade = metMira && await clickButton(page, 'Opt_trade');
  let bought = '';
  let bagBefore = 0;
  if (toTrade) {
    // The Trade list can take a few frames to lay out on a slow runner: wait for an enabled Buy.
    await waitFor(page, () => Object.entries(window.__starlit.civ_4o.dialogue.buttons ?? {}).some(([k, b]) => k.startsWith('Buy_') && b[2]), null, 15000);
    const bs = dlg(await S(page)).buttons ?? {};
    const pick = ['Buy_trail_ration', 'Buy_fruit_forest', 'Buy_creature_feed_pellet', ...Object.keys(bs)].find((k) => k.startsWith('Buy_') && bs[k]?.[2]);
    if (pick) {
      bought = pick.slice(4);
      bagBefore = bagCount(await S(page), bought);
      await clickButton(page, pick);
      // The purchase is applied on a later frame; on a slow runner that can take seconds.
      await waitFor(page, ([id, n]) => (window.__starlit.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0) > n, [bought, bagBefore], 15000);
    }
  }
  const s5 = await S(page);
  check(bought !== '' && bagCount(s5, bought) === bagBefore + 1 && civ(s5).credits < credBuy,
    `real [E] Mira + click Trade + click Buy (${bought}): bag +1, credits ${credBuy} -> ${civ(s5).credits}`, `view=${dlg(s5).view} msg=${dlg(s5).msg}`);
  await shot(page, '04_trade');
  await closeDialogue(page);

  // 6. To the Sanctuary gate (40, 26), approached from the south; E enters.
  // East of the Seed Hall (x 39.5..42.9, z 22.7..25.3), round the back to the gate's south face.
  const ok6 = await walkPath(page, [[44.8, 19.6], [44.8, 28.6], [40.0, 28.8], [40.0, 27.2, 0.45]]);
  const atGate = await waitFor(page, () => /Enter/.test(window.__starlit.prompt ?? ''), null, 4000);
  await page.keyboard.press('KeyE');
  await waitFor(page, (d) => window.__starlit.civ_4o.dungeons.inside === d && (window.__starlit.civ_4o.dungeons.rooms ?? []).length > 0, SANCTUARY, 20000);
  await page.waitForTimeout(1500);
  const s6 = await S(page);
  const rooms = civ(s6).dungeons.rooms ?? [];
  const floorY = rooms[0]?.center?.[1] ?? 0;
  check(ok6 && atGate && civ(s6).dungeons.inside === SANCTUARY && Math.abs(s6.pos[1] - floorY) < 0.5,
    'walk to the Sanctuary gate + real [E]: inside, standing on the zone floor', `pos=${s6.pos} floor=${floorY} prompt=${s6.prompt}`);
  await shot(page, '05_sanctuary');

  let minY = s6.pos[1];
  const track = async () => { const s = await S(page); minY = Math.min(minY, s.pos[1]); return s; };
  const room = async (i) => (civ(await S(page)).dungeons.rooms ?? [])[i] ?? { solved: false, points: [], center: [0, 0, 0], state: [], targets: [] };
  const throughDoor = async (i) => {
    const a = (await room(i)).center;
    const b = (await room(i + 1)).center;
    const ok = await walkPath(page, [[a[0] + 3.5, a[2]], [b[0] - 3.5, b[2]]], 0.6);
    await track();
    return ok;
  };
  // r1 -> r2
  const ok7a = await throughDoor(0);
  // 7. Mirrors: E until each matches its target.
  const r2 = await room(1);
  let presses = 0;
  for (let k = 0; k < r2.points.length; k++) {
    const pt = r2.points[k];
    await walkTo(page, pt[0], pt[1] + 1.1, 0.4, 60);
    for (let g = 0; g < 5; g++) {
      const r = await room(1);
      if (r.state[k] === r.targets[k]) break;
      await waitFor(page, () => /Rotate mirror/.test(window.__starlit.prompt ?? ''), null, 3000);
      const before = r.state[k];
      await page.keyboard.press('KeyE');
      presses++;
      await waitFor(page, ([kk, b]) => window.__starlit.civ_4o.dungeons.rooms[1].state[kk] !== b, [k, before], 4000);
    }
  }
  await waitFor(page, () => window.__starlit.civ_4o.dungeons.rooms[1].solved, null, 6000);
  const s7 = await S(page);
  check(ok7a && (await room(1)).solved && presses >= 1, `real [E] rotates the mirrors: Hall of Light solved (${presses} presses)`, JSON.stringify(await room(1)));
  await shot(page, '06_mirrors');

  // 8. Thorn Court: RMB + LMB on the defender.
  // Into the Thorn Court only as far as the doorway; the fight (with dodges) starts there.
  const c2 = (await room(1)).center;
  const c3 = (await room(2)).center;
  // Leave from the last mirror's standing spot (the mirror loop reaches every standing spot; the
  // middle mirror stands next to the lane), then through the door to the Thorn Court doorway.
  const lastM = (await room(1)).points.slice(-1)[0] ?? [c2[0] + 3, c2[2] - 2.2];
  const ok8a = await walkPath(page, [[lastM[0], lastM[1] + 1.1], [c2[0] + 3.5, c2[2]], [c3[0] - 5.0, c3[2]]], 0.6);
  const r3id = (await room(2)).id;
  const defOf = (s) => (civ(s).dungeons.enemies ?? []).find((e) => e.rid === r3id);
  const hp8 = defOf(await S(page))?.hp ?? 0;
  const f8 = await fight(page, defOf);
  await waitFor(page, () => window.__starlit.civ_4o.dungeons.rooms[2].solved, null, 8000);
  const s8 = await S(page);
  check(ok8a && hp8 > 0 && f8.locked && f8.dead && (await room(2)).solved && s8.hp > 0,
    `RMB lock + LMB fire: the Ancient Defender falls (${hp8} HP, ${f8.hits} hit bursts), explorer alive (${s8.hp} HP)`, JSON.stringify(f8));
  await shot(page, '07_fight');

  // 9. Seed Vault: plates in the shown order.
  const ok9a = await throughDoor(2);
  const r4 = await room(3);
  for (const k of r4.order ?? []) {
    const pl = r4.points[k];
    await walkTo(page, r4.center[0], r4.center[2] + 3.6, 0.6, 60);
    await walkTo(page, pl[0], pl[1], 0.3, 80);
    await page.waitForTimeout(600);
  }
  await waitFor(page, () => window.__starlit.civ_4o.dungeons.rooms[3].solved, null, 6000);
  check(ok9a && (await room(3)).solved, 'walked the pressure plates in order: Seed Vault solved', JSON.stringify(await room(3)));
  await shot(page, '08_plates');

  // 10. Chest, then back to the portal.
  const ok10a = await throughDoor(3);
  const r5 = await room(4);
  const crChest = civ(await S(page)).credits;
  await walkTo(page, r5.center[0] + 1.0, r5.center[2], 0.4, 60);
  await waitFor(page, () => /Open/.test(window.__starlit.prompt ?? ''), null, 4000);
  await page.keyboard.press('KeyE');
  await waitFor(page, (d) => (window.__starlit.civ_4o.dungeons.cleared ?? []).includes(d), SANCTUARY, 8000);
  const s10 = await S(page);
  check(ok10a && (civ(s10).dungeons.cleared ?? []).includes(SANCTUARY) && civ(s10).credits > crChest && bagCount(s10, 'sanctuary_seed') >= 1,
    `real [E] opens the chest: site cleared, +${civ(s10).credits - crChest} cr, Sanctuary seed`, `toast=${s10.toast}`);
  await page.keyboard.press('KeyE');
  await page.waitForTimeout(1200);
  check(civ(await S(page)).credits === civ(s10).credits, 'a second [E] on the chest pays nothing');
  await shot(page, '09_chest');
  let back = true;
  for (let i = 4; i > 0; i--) {
    const a = (await room(i)).center;
    const b = (await room(i - 1)).center;
    back = back && await walkPath(page, [[a[0] - 3.5, a[2]], [b[0] + 3.5, b[2]]], 0.6);
    await track();
  }
  const c0 = (await room(0)).center;
  const atExit = await walkTo(page, c0[0] - 4.4, c0[2], 0.4, 60, s => /Leave/.test(s.prompt ?? ''));
  const hasExitPrompt = await waitFor(page, () => /Leave/.test(window.__starlit.prompt ?? ''), null, 4000);
  await page.keyboard.press('KeyE');
  await waitFor(page, () => window.__starlit.civ_4o.dungeons.inside === '', null, 10000);
  await page.waitForTimeout(1200);
  const s10b = await S(page);
  check(back && atExit && hasExitPrompt && civ(s10b).dungeons.inside === '' && dist2(s10b, 40, 26) < 4.5 && s10b.pos[1] > -1,
    'walked back through every door, real [E] on the portal returns to the gate',
    `doors=${back} exit=${hasExitPrompt} pos=${s10b.pos}`);
  check(minY > floorY - 0.4, 'the zone floor held the whole run', `min y ${minY} vs ${floorY}`);

  // 11. K + reload.
  await saveK(page);
  const snapA = { cr: civ(s10b).credits, q2: qst(s10b, 'main_02_first_contact'), qw: qst(s10b, 'vq_wood_roof'), seed: bagCount(s10b, 'sanctuary_seed'), buy: bagCount(s10b, bought) };
  await reloadAt(page);
  const s11 = await S(page);
  const nowA = { cr: civ(s11).credits, q2: qst(s11, 'main_02_first_contact'), qw: qst(s11, 'vq_wood_roof'), seed: bagCount(s11, 'sanctuary_seed'), buy: bagCount(s11, bought) };
  check(JSON.stringify(snapA) === JSON.stringify(nowA) && (civ(s11).dungeons.cleared ?? []).includes(SANCTUARY) && nowA.cr > cr0,
    'real [K] + reload: credits, quests, bag and the cleared Sanctuary persist', `${JSON.stringify(snapA)} -> ${JSON.stringify(nowA)}`);

  }
  // ------------------------------------------------------------------ Part B
  if (PART.includes('B')) {
  await loadFixture(page, FIX_DEF);
  const b0 = await S(page);
  const pu = (b0.outpost?.structures ?? []).find((x) => x.module_id === 'power_unit');
  check(dist2(b0, 5, 8) < 1.2 && qst(b0, 'main_11_ashen_threat') === 'ACCEPTED' && !!pu && civ(b0).defense.phase === 'IDLE',
    '4O defense fixture loads (base, The Ashen Threat accepted, charged power unit, raid idle)', `pos=${b0.pos} q=${qst(b0, 'main_11_ashen_threat')} pu=${JSON.stringify(pu?.position)} phase=${civ(b0).defense.phase}`);

  // 12. Build Mode: B, 9 -> defense, Tab -> turret, mouse aim, LMB.
  const turrets0 = (b0.outpost?.structures ?? []).filter((x) => x.module_id === 'defense_turret').length;
  await page.keyboard.press('KeyB');
  await waitFor(page, () => window.__starlit.outpost_ui?.build_mode === true, null, 5000);
  for (let i = 0; i < 12 && (await S(page)).outpost_ui.category !== 'defense'; i++) {
    await page.keyboard.press('Digit9');
    await page.waitForTimeout(450);
  }
  for (let i = 0; i < 16 && (await S(page)).outpost_ui.selected_module !== 'defense_turret'; i++) {
    await page.keyboard.press('Tab');
    await page.waitForTimeout(450);
  }
  const bsel = (await S(page)).outpost_ui;
  // Aim with the mouse: scan screen points around the explorer until the ghost is valid within power range.
  let placedAim = null;
  const me = (await S(page)).screen;
  const ppos = pu?.position ?? [7.4, 0, 8];
  for (const r of [70, 110, 150, 190]) {
    for (let a = 0; a < 12 && !placedAim; a++) {
      const mx = Math.round(me[0] + Math.cos(a * Math.PI / 6) * r);
      const my = Math.round(me[1] + Math.sin(a * Math.PI / 6) * r * 0.8);
      await page.mouse.move(mx, my);
      await page.waitForTimeout(450);
      const o = (await S(page)).outpost_ui;
      const gd = Math.hypot(o.ghost_pos[0] - ppos[0], o.ghost_pos[2] - ppos[2]);
      if (o.ghost_valid && gd < 6.5 && gd > 1.6) placedAim = [mx, my, o.ghost_pos];
    }
    if (placedAim) break;
  }
  if (placedAim) {
    await page.mouse.click(placedAim[0], placedAim[1]);
    await waitFor(page, (n) => (window.__starlit.outpost?.structures ?? []).filter((x) => x.module_id === 'defense_turret').length > n, turrets0, 8000);
  }
  const s12 = await S(page);
  const turret = (s12.outpost?.structures ?? []).find((x) => x.module_id === 'defense_turret');
  check(bsel.category === 'defense' && bsel.selected_module === 'defense_turret' && !!turret,
    'real [B], [9] Defense, Tab Pulse Turret, mouse aim + LMB places the turret', `ui=${JSON.stringify(bsel)} aim=${JSON.stringify(placedAim)} toast=${s12.toast}`);
  await shot(page, '10_build_turret');
  await page.keyboard.press('KeyB');
  await waitFor(page, () => window.__starlit.outpost_ui?.build_mode === false, null, 5000);

  // 13. Ammo with E (approach from the explorer's side).
  let ammoOk = false;
  if (turret) {
    const tp = turret.position;
    const me2 = await S(page);
    const ax = me2.pos[0] - tp[0];
    const az = me2.pos[2] - tp[2];
    const al = Math.max(0.01, Math.hypot(ax, az));
    await walkTo(page, tp[0] + ax / al * 1.3, tp[2] + az / al * 1.3, 0.4, 60);
    if (await waitFor(page, () => /Load ammo/.test(window.__starlit.prompt ?? ''), null, 4000)) {
      await page.keyboard.press('KeyE');
      ammoOk = await waitFor(page, () => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'turret_ammo').reduce((a, x) => a + x.count, 0) < 2, null, 5000);
    }
  }
  const s13 = await S(page);
  check(ammoOk, 'real [E] loads an ammo pack into the turret', `prompt=${s13.prompt} ammo packs=${bagCount(s13, 'turret_ammo')}`);
  await walkTo(page, 5.0, 8.0, 0.8, 60);

  // 14. The raid starts by itself (The Ashen Threat + a turret), runs in game time; fight it.
  const warned = await waitFor(page, () => window.__starlit.civ_4o.defense.phase !== 'IDLE', null, 60000);
  const s14a = await S(page);
  check(warned && /RAID|Raid|raid/.test((s14a.toast ?? '') + (s14a.objective ?? '') + JSON.stringify(civ(s14a).defense)),
    'the raid warning arrives on its own', `phase=${civ(s14a).defense.phase} toast=${s14a.toast}`);
  await shot(page, '11_raid_warning');
  const hist0 = (JSON.parse(readFileSync(FIX_DEF, 'utf8')).defense_4o?.history ?? []).length;
  const raidEnd = Date.now() + 900000;
  let shotsLocked = 0;
  let midDone = false;
  while (Date.now() < raidEnd) {
    const s = await S(page);
    const ph = civ(s).defense.phase;
    if (['RECOVERY', 'COMPLETED', 'IDLE'].includes(ph) && (civ(s).defense.raiders ?? []).length === 0 && ph !== 'WARNING') {
      if (ph !== 'IDLE' || Date.now() > raidEnd - 890000) break;
    }
    const rd = civ(s).defense.raiders ?? [];
    if (!midDone && ['APPROACH', 'ASSAULT'].includes(ph) && rd.length > 0) {
      // Real [K] mid-raid, real page reload: the same raid comes back (phase, raider HP, quest).
      midDone = true;
      await saveK(page);
      const mid = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
      const savedHp = (mid?.defense_4o?.raid?.raiders ?? []).map((r) => r.hp).filter((h) => h > 0).sort((a, b) => a - b);
      await reloadAt(page);
      await waitFor(page, () => (window.__starlit.civ_4o.defense.raiders ?? []).length > 0, null, 30000);
      const sm = await S(page);
      const liveHp = (civ(sm).defense.raiders ?? []).map((r) => r.hp).sort((a, b) => a - b);
      check(['APPROACH', 'ASSAULT'].includes(mid?.defense_4o?.raid?.phase) && civ(sm).defense.phase === mid?.defense_4o?.raid?.phase && JSON.stringify(savedHp) === JSON.stringify(liveHp)
        && ['ACCEPTED', 'IN_PROGRESS'].includes(qst(sm, 'main_11_ashen_threat')) && (mid?.defense_4o?.history ?? []).length === hist0,
        'real [K] mid-raid + page reload: the same raid phase, same raider HP, quest still active, no win recorded yet',
        JSON.stringify({ saved: savedHp, live: liveHp, phase: civ(sm).defense.phase, q: qst(sm, 'main_11_ashen_threat') }));
      continue;
    }
    if (rd.length > 0) {
      const tgt = rd.slice().sort((a, b) => Math.hypot(a.pos[0] - s.pos[0], a.pos[1] - s.pos[2]) - Math.hypot(b.pos[0] - s.pos[0], b.pos[1] - s.pos[2]))[0];
      const f = await fight(page, (x) => (civ(x).defense.raiders ?? []).find((e) => e.name === tgt.name), 40000);
      if (f.locked) shotsLocked++;
    } else {
      await page.waitForTimeout(1500);
    }
  }
  await page.waitForTimeout(1500);
  const s14 = await S(page);
  check(shotsLocked >= 1 && civ(s14).defense.shots > 0 && s14.hp > 0, `RMB + LMB on raiders with the turret firing (${civ(s14).defense.shots} turret shots), explorer alive`, `phase=${civ(s14).defense.phase} hp=${s14.hp}`);
  await shot(page, '12_raid');

  // 15. K + reload: one win record.
  await saveK(page);
  const saved = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
  const hist = saved?.defense_4o?.history ?? [];
  await reloadAt(page);
  const s15 = await S(page);
  const saved2 = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
  check(hist.length === hist0 + 1 && hist[hist.length - 1]?.result === 'won' && (s15.outpost?.structures ?? []).some((x) => x.module_id === 'defense_turret'),
    'raid won and saved once; reload keeps the turret', JSON.stringify(hist));
  await saveK(page);
  const hist2 = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY))?.defense_4o?.history ?? [];
  check(hist2.length === hist.length && (saved2?.defense_4o?.history ?? []).length === hist.length, 'reload + save again: still one win record (no second reward)', `${hist.length} -> ${hist2.length}`);
  const q11 = saved2?.quests_4o?.records?.main_11_ashen_threat ?? {};
  const q11live = civ(s15).quests?.main_11_ashen_threat ?? [];
  check(midDone && JSON.stringify(q11.progress ?? []) === JSON.stringify(q11live[1] ?? []) && (q11.progress ?? []).some((v) => v > 0),
    'The Ashen Threat progress counts the defended raid and survives the reload', JSON.stringify({ saved: q11, live: q11live }));
  }

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 5).join(' | '));
  await context.close();
} catch (e) {
  check(false, 'playthrough ran to the end', String(e?.stack ?? e));
} finally {
  await browser.close();
}
console.log(`WEB 4O: ${total - failed}/${total} passed`);
process.exit(failed === 0 ? 0 : 1);
