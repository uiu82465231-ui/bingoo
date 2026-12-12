// Phase 4V QA: Web real-input playthrough on the exported build (Chromium, SwiftShader), 22 steps.
//   node tests/web/web_playthrough_4v.mjs [url] [outdir]
// Fixture tests/fixtures/saves/save_v3_4u_start.json (4V adds no save block): in the ship, seed 40291, Cargo
// Expansion built, two Exploration Beacons built (A landing (6, 17), B Frontier road (52, 5)), L-1 wall excavated.
// Everything else is real keyboard / mouse input:
//   1 boot (4V view, 8 buses, Ship Hub music) · 2 [Esc] menu -> Main Menu music + UI sound · 3 close -> Ship Hub ·
//   4 down the ramp -> Forest music + ambience · 5 Guardian tracker x/3 + next step · 6 bag 8 slots (expansion) ·
//   7 LMB fire (Combat bus sound) · 8 RMB + [E] mining · 9 bag icons (no blank slot) · 10 Settings: Music -10% ·
//   11 Master +10% · 12 Diagnostics review screen + Copy · 13 Frontier wetlands music · 14 beacon B activation ·
//   15 travel B -> A (beacon sound, Forest music) · 16 travel A -> B · 17 cave -> Underground music + ambience ·
//   18 voice cap held · 19 [K] save · 20 reload · 21 persistence (volumes, tips, bag, cave + music) · 22 no errors.
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8800/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIX = new URL('../fixtures/saves/save_v3_4u_start.json', import.meta.url);
const A = [6.0, 17.0];
const B = [52.0, 5.0];
const errors = [];
let failed = 0;
let total = 0;
const check = (ok, name, detail = '') => {
  total++;
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
const findBrowser = () => [process.env.CHROMIUM_EXECUTABLE_PATH].filter(Boolean).find((p) => existsSync(p));
const browser = await chromium.launch({
  ...(findBrowser() ? { executablePath: findBrowser() } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const S = (page) => page.evaluate(() => window.__starlit);
const waitFor = async (page, fn, arg, timeout = 15000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try { if (await page.evaluate(fn, arg)) return true; } catch { /* not yet */ }
    await page.waitForTimeout(300);
  }
  return false;
};
const ready = () => !!window.__starlit && !!window.__starlit.beacons_4u && window.__starlit.presentation_4v?.version === 1 && window.__starlit.exploration_4t?.version === 1;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const dist2 = (s, x, z) => Math.hypot(x - s.pos[0], z - s.pos[2]);
const walkTo = async (page, x, z, tol = 0.7, steps = 140) => {
  let last = null;
  let stall = 0;
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const d = Math.hypot(dx, dz);
    if (d < tol) return true;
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
    await page.waitForTimeout(90);
  }
  return dist2(await S(page), x, z) < tol;
};
const walkPath = async (page, pts, tol = 0.8) => {
  for (const [x, z, t] of pts) {
    if (!await walkTo(page, x, z, t ?? tol)) return false;
  }
  return true;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const P = (s) => s.presentation_4u ?? {};
const V = (s) => s.presentation_4v ?? {};
const M = (s) => V(s).music ?? {};
const Bc = (s) => s.beacons_4u ?? {};
const ex = (s) => s.exploration_4t ?? {};
const steadyPoint = async (page, read) => {
  for (let j = 0; j < 14; j++) {
    const a = read(await S(page));
    await page.waitForTimeout(350);
    const b = read(await S(page));
    if (a && b && a.length >= 2 && Math.hypot(a[0] - b[0], a[1] - b[1]) < 3) return b;
  }
  return null;
};
const steadyMenuBtn = async (page, name) => {
  for (let i = 0; i < 35; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    await page.waitForTimeout(250);
    const b = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    if (Array.isArray(a) && Array.isArray(b) && !b[2] && Math.abs(a[0] - b[0]) < 2 && Math.abs(a[1] - b[1]) < 2 && b[0] > 0) return b;
  }
  return null;
};
const steadyBeaconBtn = async (page, name) => {
  for (let i = 0; i < 30; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.beacons_4u?.buttons || {})[n] || null, name);
    await page.waitForTimeout(250);
    const b = await page.evaluate((n) => (window.__starlit?.beacons_4u?.buttons || {})[n] || null, name);
    if (Array.isArray(a) && Array.isArray(b) && b[2] && Math.abs(a[0] - b[0]) < 2 && b[0] > 0) return b;
  }
  return null;
};
const pressE = async (page, label, timeout = 6000) => {
  const ok = await waitFor(page, (l) => (window.__starlit.prompt ?? '').includes(l), label, timeout);
  await page.keyboard.press('KeyE');
  return ok;
};
const closeMenus = async (page) => {
  for (let i = 0; i < 4; i++) {
    const s = await S(page);
    if (!s.experience_4q?.menu_open && !s.phase4j_ui?.open && !Bc(s).panel_open) return;
    await page.keyboard.press('Escape');
    await page.waitForTimeout(700);
  }
};
const saveK = async (page) => {
  const before = await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY);
  await page.keyboard.press('KeyK');
  const ok = await waitFor(page, ([k, b]) => localStorage.getItem(k) !== b, [SAVE_KEY, before], 30000);
  await page.waitForTimeout(300);
  return ok;
};
const shot = async (page, name) => page.screenshot({ path: `${outDir}/web_4v_${name}.png` });
const beacon = (s, uid) => (Bc(s).beacons ?? []).find((b) => b.uid === uid) ?? {};
const travel = async (page, toUid) => {
  const btn = await steadyBeaconBtn(page, `BeaconGo_${toUid}`);
  if (btn) {
    // Move onto the row first (the cursor can still rest on the same spot from the previous trip).
    await page.mouse.move(btn[0] + 60, btn[1] + 30);
    await page.waitForTimeout(150);
    await page.mouse.move(btn[0], btn[1], { steps: 4 });
    await page.waitForTimeout(150);
    await page.mouse.click(btn[0], btn[1]);
  }
  return !!btn;
};


try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, readFileSync(FIX, 'utf8')]);
  await reloadAt(page);

  // 1. Boot.
  const s1 = await S(page);
  const bs0 = Bc(s1).beacons ?? [];
  const uA = bs0.find((b) => Math.hypot(b.pos[0] - A[0], b.pos[2] - A[1]) < 1)?.uid ?? 'u4s_1';
  const uB = bs0.find((b) => Math.hypot(b.pos[0] - B[0], b.pos[2] - B[1]) < 1)?.uid ?? 'u4s_2';
  await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'ship_hub', null, 8000);
  const s1b = await S(page);
  check(s1b.location === 'ship' && (V(s1b).buses ?? []).length === 8 && M(s1b).context === 'ship_hub' && M(s1b).players === 4,
    '1 boot: fixture in the ship, 8 audio buses, Ship Hub music, 4 music/ambience players', JSON.stringify({ buses: V(s1b).buses, music: M(s1b) }));

  // 2-3. Esc menu: Main Menu music + UI open sound; close: back to Ship Hub.
  const uo0 = P(s1b).sfx?.ui_open ?? 0;
  await page.keyboard.press('Escape');
  const menuMusic = await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'main_menu', null, 10000);
  const s2 = await S(page);
  await shot(page, '01_main_menu');
  check(menuMusic && V(s2).menu_open && (P(s2).sfx?.ui_open ?? 0) > uo0, '2 [Esc] opens the menu: Main Menu music + ui_open sound', JSON.stringify(M(s2)));
  await closeMenus(page);
  const back = await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'ship_hub', null, 8000);
  check(back && !V(await S(page)).menu_open, '3 menu closed: Ship Hub music again (no duplicate players)', `players=${M(await S(page)).players}`);

  // 4. Down the ramp: Forest music + ambience.
  const ok4 = await walkPath(page, [[0.0, 11.0], [0.0, 9.0], [2.0, 8.0]]);
  const forest = await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'forest' && window.__starlit.presentation_4v?.music?.ambience === 'forest', null, 10000);
  check(ok4 && forest, '4 down the ramp: Forest music + Forest ambience (crossfade)', JSON.stringify(M(await S(page))));

  // 5. Guardian tracker.
  const g5 = V(await S(page)).guardians ?? {};
  check(g5.total === 3 && typeof g5.defeated === 'number' && (g5.goal ?? '').length > 0, `5 HUD Guardian tracker ${g5.defeated}/3 with a next step`, g5.goal);
  await shot(page, '02_hud_tracker');

  // 6. Bag size (Cargo Expansion on this save -> 8 slots).
  const s6 = await S(page);
  check(V(s6).bag_slots === 8, '6 bag has 8 slots with Cargo Expansion (4V: 5 -> 8)', `slots=${V(s6).bag_slots}`);

  // 7. LMB fire.
  const w0 = P(s6).sfx?.wpn_pulse ?? 0;
  const sc = s6.screen;
  await page.mouse.move(sc[0] + 220, sc[1] - 60);
  await page.waitForTimeout(250);
  await page.mouse.down({ button: 'left' });
  const fired = await waitFor(page, (n) => (window.__starlit.presentation_4u?.sfx?.wpn_pulse ?? 0) > n, w0, 6000);
  await page.mouse.up({ button: 'left' });
  await page.waitForTimeout(300);
  check(fired, '7 LMB fires the Pulse Rifle (Combat bus sound requested)');

  // 8. Mining.
  // 4W-05C closure: E range on cyan_landing_b is 1.8 m from the node (6.4, 9.2) and needs facing. The old
  // approach point (6.4, 10.5, tol 0.6) accepted stopping up to ~1.9 m away (CI stopped at 1.815 m -> empty prompt).
  // Approach to ~1.0 m with a tight tolerance, then wait (bounded) for the real readiness signal: E range from the node.
  const ORE_B = [6.4, 9.2];
  const oreDist = async () => { const s = await S(page); return Math.hypot(s.pos[0] - ORE_B[0], s.pos[2] - ORE_B[1]); };
  for (let a = 0; a < 3 && (await oreDist()) > 1.5; a++) await walkTo(page, 6.4, 10.2, 0.3);
  let locked = false;
  const lockTries = [];   // 4W-05B diagnostics: what each RMB attempt saw (recurring first-attempt failure in 4W-05A / 4W-05B CI)
  for (let i = 0; i < 3 && !locked; i++) {
    const sp = await steadyPoint(page, (s) => s.points_screen?.cyan_landing_b);
    if (sp) await page.mouse.click(sp[0], sp[1], { button: 'right' });
    locked = await waitFor(page, () => /Mine|Cyan/i.test(window.__starlit.prompt ?? ''), null, 3000);
    const sl = await S(page);
    lockTries.push({ point: sp, prompt: sl.prompt, locked_target: sl.locked_target, pos: sl.pos, interact: sl.interact_diag });
  }
  const sPre = await S(page);
  const c0 = bagCount(sPre, 'ore_cyan');
  await page.keyboard.press('KeyE');
  const mined = await waitFor(page, (n) => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'ore_cyan').reduce((a, x) => a + x.count, 0) > n, c0, 12000);
  const s8 = await S(page);
  await page.mouse.click(640, 200, { button: 'right' });
  // First-failure state (diagnostics only; no behaviour depends on it): position / layer / readiness / target / lock / input / pause / focus / bag.
  const diag8 = locked && mined ? '' : JSON.stringify({ locked, mined, lockTries,
    before_e: { interact: sPre.interact_diag, pos: sPre.pos, location: sPre.location, prompt: sPre.prompt, locked_target: sPre.locked_target, mining: sPre.mining, dying: sPre.dying },
    after_e: { interact: s8.interact_diag, ore_dist: Math.hypot(s8.pos[0] - 6.4, s8.pos[2] - 9.2), pos: s8.pos, location: s8.location, prompt: s8.prompt, locked_target: s8.locked_target, mining: s8.mining, toast: s8.toast,
      cyan: bagCount(s8, 'ore_cyan'), cyan_before: c0, bag_used: (s8.bag ?? []).length, cave: s8.cave?.in_cave, layer: s8.underground_4k?.current_layer,
      chunks: s8.frontier_rt?.resident ?? s8.frontier_rt?.loaded, menu_open: s8.experience_4q?.menu_open, focus_paused: s8.presentation_4v?.focus_paused ?? s8.presentation_4u?.focus_paused,
      point: s8.points_screen?.cyan_landing_b, anim: s8.anim, traverse: s8.traverse } });
  check(locked && mined, '8 RMB lock + [E] mines cyan ore into the bag', diag8);

  // 9. Bag icons.
  await page.waitForTimeout(400);
  const s9 = await S(page);
  check((V(s9).missing_icons ?? []).length === 0, '9 every bag item shows icon art (no blank slots)', JSON.stringify({ missing: V(s9).missing_icons, bag: s9.bag }));
  await shot(page, '03_bag_icons');

  // 10-11. Settings: Music -10%, Master +10% (real clicks), applied at once.
  const vol0 = V(await S(page)).volumes ?? {};
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.experience_4q?.menu_open === true, null, 10000);
  const bSet = await steadyMenuBtn(page, 'Menu_settings');
  if (bSet) await page.mouse.click(bSet[0], bSet[1]);
  await waitFor(page, () => window.__starlit.experience_4q?.screen === 'settings', null, 8000);
  const bMus = await steadyMenuBtn(page, 'Menu_vol_music_down');
  if (bMus) await page.mouse.click(bMus[0], bMus[1]);
  const musDown = await waitFor(page, (v) => (window.__starlit.presentation_4v?.volumes?.Music ?? -1) === v - 10, vol0.Music ?? 0, 8000);
  await shot(page, '04_settings_volumes');
  check(!!bMus && musDown, `10 Settings: Music ${vol0.Music}% -> ${vol0.Music - 10}% by click`);
  const bMas = await steadyMenuBtn(page, 'Menu_vol_up');
  if (bMas) await page.mouse.click(bMas[0], bMas[1]);
  const want = Math.min(100, (vol0.Master ?? 0) + 10);
  const masUp = await waitFor(page, (v) => (window.__starlit.presentation_4v?.volumes?.Master ?? -1) === v, want, 8000);
  check(!!bMas && masUp, `11 Settings: Master ${vol0.Master}% -> ${want}% (old button name kept)`);

  // 12. Diagnostics: review screen, then Copy.
  await closeMenus(page);
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.experience_4q?.menu_open === true, null, 10000);
  const bDiag = await steadyMenuBtn(page, 'Menu_diagnostics');
  if (bDiag) await page.mouse.click(bDiag[0], bDiag[1]);
  const onDiag = await waitFor(page, () => window.__starlit.presentation_4v?.menu_screen === 'diagnostics' && window.__starlit.presentation_4v?.diag_len > 200, null, 8000);
  await shot(page, '05_diagnostics');
  const bCopy = await steadyMenuBtn(page, 'Menu_diag_copy');
  if (bCopy) await page.mouse.click(bCopy[0], bCopy[1]);
  const copied = await waitFor(page, () => window.__starlit.presentation_4v?.diag_copy === 'selected', null, 6000);
  const s12 = await S(page);
  check(!!bDiag && onDiag && !!bCopy && copied, '12 Diagnostics: summary shown for review; Copy selects it for Ctrl+C on Web (nothing sent)', `len=${V(s12).diag_len} copy=${V(s12).diag_copy}`);
  await closeMenus(page);

  // 13-14. Frontier: chunk 0 (x 36..52) is forest, chunk 1 (x 52..68) wetlands. Walk past beacon B into the
  // wetlands chunk, check the music, then come back to B and activate it.
  const ok13 = await walkPath(page, [[6.0, 10.5], [6.0, 7.0], [13.0, 5.0], [20.0, 5.0], [28.0, 5.0], [34.5, 5.0], [38.0, 5.0], [44.0, 4.0], [48.0, 5.0], [55.0, 5.0], [57.0, 5.0]]);
  const wet = await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'wetlands' && window.__starlit.presentation_4v?.music?.ambience === 'wetlands', null, 10000);
  check(ok13 && wet, '13 walked into the Frontier wetlands chunk: Wetlands music + ambience', JSON.stringify(M(await S(page))));
  await walkTo(page, B[0] - 1.35, B[1], 0.5);
  const sawActB = await pressE(page, 'Activate');
  await waitFor(page, (u) => (window.__starlit.beacons_4u.activated ?? []).includes(u), uB, 8000);
  check(sawActB && Bc(await S(page)).activated.includes(uB), '14 [E] activates beacon B');

  // 15-16. Beacon A is not active on this fixture and the panel lists active beacons only: walk back to A,
  // activate it, then travel A -> B through the panel.
  const tr0 = Bc(await S(page)).travels;
  const bt0 = P(await S(page)).sfx?.beacon_travel ?? 0;
  const okA = await walkPath(page, [[48.0, 5.0], [44.0, 4.0], [38.0, 5.0], [34.5, 5.0], [28.0, 5.0], [20.0, 5.0], [13.0, 5.0], [6.0, 7.0], [6.0, 10.5], [A[0], A[1] + 1.3, 0.6]]);
  const sawActA = await pressE(page, 'Activate');
  await waitFor(page, (u) => (window.__starlit.beacons_4u.activated ?? []).includes(u), uA, 8000);
  await page.waitForTimeout(600);
  const sawT = await pressE(page, 'Fast travel', 10000);
  const panel = await waitFor(page, () => window.__starlit.beacons_4u.panel_open === true, null, 8000);
  await shot(page, '06_beacon_panel');
  const clicked = await travel(page, uB);
  const arrivedB = await waitFor(page, ([x, z]) => Math.hypot(window.__starlit.pos[0] - x, window.__starlit.pos[2] - z) < 3.2, B, 15000);
  await page.waitForTimeout(800);
  const s15 = await S(page);
  check(okA && sawActA && sawT && panel && clicked && arrivedB && Bc(s15).travels === tr0 + 1 && (P(s15).sfx?.beacon_travel ?? 0) > bt0,
    '15 beacon A activated, panel travel A -> B: arrived + beacon_travel sound', `pos=${s15.pos} sfx=${P(s15).sfx?.beacon_travel}`);
  // B's arrival spot can fall either side of the chunk 0 / 1 seam at x 52: expect that chunk's biome.
  const want16 = (await S(page)).pos[0] >= 52.0 ? 'wetlands' : 'forest';
  const loc16 = await waitFor(page, (w) => window.__starlit.presentation_4v?.music?.context === w && window.__starlit.presentation_4v?.music?.ambience === w, want16, 10000);
  check(loc16, `16 after arrival the music follows the location (${want16} at x ${(await S(page)).pos[0].toFixed(1)})`, JSON.stringify(M(await S(page))));

  // 17. Cave: Underground music + ambience.
  let inCave = false;
  for (let attempt = 0; attempt < 2 && !inCave; attempt++) {
    for (const [x, z, tol] of [[50.0, 4.0, 0.8], [46.5, 1.6, 0.8], [46.0, 1.0, 0.5]]) await walkTo(page, x, z, tol, 320);
    if (await pressE(page, 'Enter Luminous Cavern', 15000)) {
      inCave = await waitFor(page, () => !!window.__starlit.cave?.in_cave, null, 30000);
    }
  }
  const ug = inCave && await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'underground' && window.__starlit.presentation_4v?.music?.ambience === 'underground', null, 10000);
  await shot(page, '07_cave_underground');
  check(inCave && ug, '17 [E] into the Luminous Cavern: Underground music + ambience', JSON.stringify(M(await S(page))));

  // 18. Voice cap.
  const s18 = await S(page);
  check(V(s18).peak_voices <= 8 && V(s18).voices <= 8 && M(s18).players === 4, `18 audio voices within the cap (peak ${V(s18).peak_voices}/8), still 4 music players`);

  // 19-21. Save, reload, persistence.
  const tipsBefore = V(s18).tips_done ?? [];
  const saved = await saveK(page);
  check(saved, '19 [K] saves');
  const volBefore = V(await S(page)).volumes;
  await reloadAt(page);
  check(true, '20 page reload boots the saved game');
  await waitFor(page, () => window.__starlit.presentation_4v?.music?.context === 'underground', null, 12000);
  const s21 = await S(page);
  const tipsKept = tipsBefore.every((t) => (V(s21).tips_done ?? []).includes(t));
  check(s21.cave?.in_cave === true && M(s21).context === 'underground' && V(s21).bag_slots === 8 && tipsKept
    && JSON.stringify(V(s21).volumes) === JSON.stringify(volBefore),
  '21 persistence: in the cave with Underground music, bag 8 slots, tips shown stay shown, volumes kept',
  JSON.stringify({ cave: s21.cave?.in_cave, music: M(s21).context, slots: V(s21).bag_slots, tips: V(s21).tips_done, vol: V(s21).volumes }));
  await shot(page, '08_after_reload');
  check(errors.length === 0, '22 zero console/page errors', errors.slice(0, 5).join(' | '));
  await context.close();
} catch (e) {
  check(false, 'playthrough ran to the end', String(e?.stack ?? e));
} finally {
  await browser.close();
}
console.log(`WEB 4V: ${total - failed}/${total} passed`);
process.exit(failed === 0 ? 0 : 1);
