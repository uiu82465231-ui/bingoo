// Phase 4N Web Playthrough QA (Living Planet first loop), real keys and mouse only:
//   1. Boot, real [K] save, then load the committed 4N start fixture
//      (tests/fixtures/saves/save_v3_4n_web.json: explorer at (34.5, 0, 5) by the
//      Frontier Gate with Lumen following, an empty Grow Bed on the
//      Frontier floor at (38.6, 0, 7.4), 1 Clean water, planet seed 4242 in the spore wind forecast)
//   2. The HUD weather line shows the forecast (no F3)
//   3. Real WASD north across the z = -3 chunk seam to the marsh west bank
//   4. The spore wind starts in game time: HUD + drifting motes
//   5. Wait for the moths to open a pod (nothing forces it)
//   6. Walk to the ready pod, real RMB lock-on, real [E]: the 0.9 s harvest
//      lands one pollen; the pod turns recovering
//   7. Real [I] Bag shows it; Esc; real [K] mid-storm save + reload keeps the event, the recovering pod and the pollen
//   8. Walk back to the Grow Bed: real [E] plant, real [E] water
//   9. Real [K] save, reload: pollen planted, bed growing, the clock kept
//      running (no restart), the harvested pod keeps its saved state
//  10. Zero console/page errors
// The test only reads window.__starlit; every action is a key press or a click.
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8791/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIXTURE = new URL('../fixtures/saves/save_v3_4n_web.json', import.meta.url);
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
// Node-side poll: a predicate that throws (state briefly missing) counts as "not yet".
// Game time can run several times slower than wall time under SwiftShader on CI,
// so waits for game events use long wall-clock limits.
const waitFor = async (page, fn, arg, timeout = 15000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try { if (await page.evaluate(fn, arg)) return true; } catch { /* not yet */ }
    await page.waitForTimeout(400);
  }
  return false;
};
const ready = () => !!window.__starlit && !!window.__starlit.planet && window.__starlit.planet.world_ms !== undefined;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
// Presses last >= 300 ms: at ~2 fps (slow CI runner, SwiftShader) shorter presses are lost.
const walkTo = async (page, x, z, tol = 0.7, steps = 90) => {
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    const d = Math.hypot(dx, dz);
    if (d < tol) return true;
    const k = d > 0.01 ? Math.max(1, 1.7 / d) : 1;
    await walkStep(page, dx * k, dz * k);
    await page.waitForTimeout(120);
  }
  const s = await S(page);
  return Math.hypot(x - s.pos[0], z - s.pos[2]) < tol;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const bed = (s) => (s.outpost?.structures ?? []).find((x) => x.module_id === 'grow_bed');

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  // SwiftShader renders ~1-2 fps; a screenshot waits for a frame, which can take
  // longer than Playwright's 30 s action default on a slow CI runner.
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);
  const fixture = readFileSync(FIXTURE, 'utf8');
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, fixture]);
  await reloadAt(page);

  // 1-2. Fixture + forecast on the HUD.
  const s1 = await S(page);
  check(Math.hypot(s1.pos[0] - 34.5, s1.pos[2] - 5) < 1.2 && s1.pet === 'following', '4N start save loads on Web (explorer at (34.5, 0, 5), Lumen following)', `pos=${s1.pos} pet=${s1.pet}`);
  check(s1.planet.seed === 4242 && s1.planet.kind === 'spore_wind' && s1.planet.phase === 'forecast', 'planet clock: seed 4242, spore wind forecast', JSON.stringify({ k: s1.planet.kind, p: s1.planet.phase, ms: s1.planet.world_ms }));
  check(/Forecast: Spore wind/.test(s1.planet.hud ?? ''), 'HUD weather line shows the forecast without F3', s1.planet.hud);
  await page.screenshot({ path: `${outDir}/web_4n_start.png` });

  // 3. WASD north across the seam to the marsh west bank.
  let ok3 = await walkTo(page, 37.5, 5.4);
  ok3 = ok3 && await walkTo(page, 40.0, 1.0);
  const chunks0 = ((await S(page)).frontier_rt?.active_chunks ?? []).join(' ');
  ok3 = ok3 && await walkTo(page, 40.0, -6.0);
  const s3a = await S(page);
  // Through the marsh gap at z -18 (widened in 4O: the Crystal Highlands west
  // wall now ends at z -16.6, the Giant Root rim wall at x 41.6; ~2.6 m clear).
  ok3 = ok3 && await walkTo(page, 42.2, -12.5);
  ok3 = ok3 && await walkTo(page, 42.2, -18.0, 0.5);
  ok3 = ok3 && await walkTo(page, 45.6, -18.0, 0.5);
  ok3 = ok3 && await walkTo(page, 46.2, -21.8);
  const s3 = await S(page);
  check(ok3 && s3a.pos[2] < -3.0, 'real WASD crosses the z = -3 seam and reaches the marsh bank', `pos=${s3.pos} seamZ=${s3a.pos[2]}`);
  check((s3a.frontier_rt?.active_chunks ?? []).join(' ') !== chunks0, 'Frontier chunks streamed across the seam', `${chunks0} -> ${(s3a.frontier_rt?.active_chunks ?? []).join(' ')}`);
  check(Math.abs(s3.pos[1]) < 0.3, 'explorer stays on the ground (no fall through)', `y=${s3.pos[1]}`);

  // 4. The spore wind arrives in game time.
  const windy = await waitFor(page, () => window.__starlit.planet.weather === 'spore_wind', null, 480000);
  const s4 = await S(page);
  check(windy && s4.planet.pollen_air && s4.planet.motes_emitting && /Spore wind/.test(s4.planet.hud ?? ''), 'spore wind: HUD + drifting motes + pollen in the air', JSON.stringify({ w: s4.planet.weather, hud: s4.planet.hud, motes: s4.planet.motes_emitting }));
  await page.screenshot({ path: `${outDir}/web_4n_marsh_wind.png` });

  // 5. Wait for a moth to open a pod.
  const gotPod = await waitFor(page, () => Object.values(window.__starlit.eco.pods).some((p) => p.status === 'ready'), null, 480000);
  const s5 = await S(page);
  // The nearest ready pod (approached from the explorer's dry-bank side).
  const readyIds = Object.keys(s5.eco.pods).filter((k) => s5.eco.pods[k].status === 'ready');
  const dist = (k) => { const q = s5.points?.[k] ?? [0, 0, 0]; return Math.hypot(q[0] - s5.pos[0], q[2] - s5.pos[2]); };
  readyIds.sort((a, b) => dist(a) - dist(b));
  const readyId = readyIds[0];
  check(gotPod && !!readyId, 'a moth opens a pod during the spore wind', JSON.stringify(s5.eco.pods));

  // 6. Walk to the pod (from its west / bank side), RMB lock, E.
  const pp = s5.points?.[readyId] ?? [46.8, 0, -25.1];
  const ax = s5.pos[0] - pp[0];
  const az = s5.pos[2] - pp[2];
  const al = Math.max(0.01, Math.hypot(ax, az));
  await walkTo(page, pp[0] + (ax / al) * 1.1, pp[2] + (az / al) * 1.1, 0.5, 120);
  // Real RMB, retried: at ~2 fps on a CI runner the camera is still easing after the walk, so
  // wait until the pod's screen point is steady (two reads within 3 px) before each click.
  let s6b = await S(page);
  for (let i = 0; i < 3; i++) {
    let sp = null;
    for (let j = 0; j < 12; j++) {
      await page.waitForTimeout(500);
      const a = (await S(page)).points_screen?.[readyId];
      await page.waitForTimeout(400);
      const b = (await S(page)).points_screen?.[readyId];
      if (a && b && Math.hypot(a[0] - b[0], a[1] - b[1]) < 3) { sp = b; break; }
    }
    if (sp) await page.mouse.click(sp[0], sp[1], { button: 'right' });
    await waitFor(page, () => (window.__starlit.locked_target ?? '') !== '', null, 4000);
    s6b = await S(page);
    if (s6b.locked_target !== '' && /Harvest wetland pollen/.test(s6b.prompt ?? '')) break;
  }
  check(s6b.locked_target !== '' && /Harvest wetland pollen/.test(s6b.prompt ?? ''), 'real RMB locks onto the ready pod', `locked=${s6b.locked_target} prompt=${s6b.prompt}`);
  const pollen0 = bagCount(s6b, 'wetland_pollen');
  await page.keyboard.press('KeyE');
  await waitFor(page, (id) => window.__starlit.eco.pods[id].status === 'recovering', readyId, 20000);
  await page.waitForTimeout(600);
  const s6 = await S(page);
  check(bagCount(s6, 'wetland_pollen') === pollen0 + 1 && s6.eco.pods[readyId].status === 'recovering', 'real [E] harvest: +1 pollen, pod recovering', `bag=${JSON.stringify(s6.bag)} pod=${JSON.stringify(s6.eco.pods[readyId])}`);
  await page.screenshot({ path: `${outDir}/web_4n_harvest.png` });

  // 7. Bag.
  await page.keyboard.press('KeyI');
  const inv = await waitFor(page, () => window.__starlit?.phase4j_ui?.tab === 'inventory', null, 8000);
  await page.screenshot({ path: `${outDir}/web_4n_bag.png` });
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit?.phase4j_ui?.open === false, null, 8000);
  check(inv && bagCount(s6, 'wetland_pollen') >= 1, 'real [I] opens the Bag with the pollen', `pollen=${bagCount(s6, 'wetland_pollen')}`);

  // 7b. Save mid-event (spore wind still blowing, pod recovering) and reload.
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1200);
  const mid = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
  const midPod = mid.ecosystem?.pods?.[readyId] ?? {};
  await reloadAt(page);
  const s7 = await S(page);
  check(mid.planet_4n.seg_idx === s7.planet.seg_idx && s7.planet.world_ms >= mid.planet_4n.world_ms && s7.planet.kind === "spore_wind"
    && midPod.status === 'recovering' && s7.eco.pods[readyId].status === 'recovering' && s7.eco.pods[readyId].recover_ms <= midPod.recover_ms
    && bagCount(s7, 'wetland_pollen') === pollen0 + 1,
  'mid-storm K + reload: same weather event, pod still recovering, pollen kept',
  JSON.stringify({ saved: { seg: mid.planet_4n.seg_idx, ms: mid.planet_4n.world_ms, pod: midPod }, now: { seg: s7.planet.seg_idx, ms: s7.planet.world_ms, w: s7.planet.weather, pod: s7.eco.pods[readyId] } }));

  // 8. Back to the Grow Bed.
  // Back through the marsh gap at z -18 (see step 3).
  let ok8 = await walkTo(page, 46.2, -21.8, 0.8, 120);
  ok8 = ok8 && await walkTo(page, 45.6, -18.0, 0.5, 120);
  ok8 = ok8 && await walkTo(page, 42.2, -18.0, 0.5, 120);
  ok8 = ok8 && await walkTo(page, 42.2, -12.5, 0.8, 120);
  ok8 = ok8 && await walkTo(page, 40.0, -6.0, 0.8);
  ok8 = ok8 && await walkTo(page, 40.0, 2.0, 0.8);
  const b0 = bed(await S(page));
  // Approach from the open north side first (mushroom trees stand east of the
  // bed: from there the nearest prompt can be "Cut Alien Wood"). E is pressed
  // only once the Grow Bed prompt shows.
  let atBed = false;
  for (const [ox, oz] of [[0.0, -1.4], [1.6, -0.6], [-1.5, 0.0]]) {
    await walkTo(page, b0.position[0] + ox, b0.position[2] + oz, 0.5);
    for (let i = 0; i < 12 && !atBed; i++) {
      const s = await S(page);
      if ((s.prompt ?? '').startsWith('Grow Bed')) { atBed = true; break; }
      await walkStep(page, (b0.position[0] - s.pos[0]) * 0.5, (b0.position[2] - s.pos[2]) * 0.5);
      await page.waitForTimeout(250);
    }
    if (atBed) break;
  }
  ok8 = ok8 && atBed;
  const s8a = await S(page);
  check(ok8 && (s8a.prompt ?? '').startsWith('Grow Bed (Empty)'), 'walked back: the Grow Bed prompt shows', `pos=${s8a.pos} prompt=${s8a.prompt}`);
  await page.keyboard.press('KeyE');
  await waitFor(page, () => (window.__starlit.outpost.structures.find((x) => x.module_id === 'grow_bed')?.grow_stage ?? 0) === 1, null, 10000);
  await page.waitForTimeout(400);
  await page.keyboard.press('KeyE');
  await waitFor(page, () => (window.__starlit.outpost.structures.find((x) => x.module_id === 'grow_bed')?.grow_stage ?? 0) >= 2, null, 10000);
  const s8 = await S(page);
  const b8 = bed(s8);
  check(b8.grow_stage >= 2 && bagCount(s8, 'wetland_pollen') === pollen0 && bagCount(s8, 'water_clean') === 0, 'real [E] plants the pollen and waters the bed', JSON.stringify(b8));
  await page.screenshot({ path: `${outDir}/web_4n_growbed.png` });

  // 9. K, reload.
  await page.waitForTimeout(1500);
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1200);
  const saved = JSON.parse(await page.evaluate((k) => localStorage.getItem(k), SAVE_KEY));
  check(!!saved.planet_4n && saved.planet_4n.seed === 4242, 'SaveV3 holds the planet_4n block', JSON.stringify(saved.planet_4n));
  await reloadAt(page);
  const s9 = await S(page);
  const b9 = bed(s9);
  check(b9 && b9.grow_stage >= 2 && bagCount(s9, 'wetland_pollen') === pollen0, 'reload: bed still planted and growing, bag unchanged', JSON.stringify({ b9, bag: s9.bag }));
  check(s9.planet.world_ms >= saved.planet_4n.world_ms && s9.planet.seg_idx === saved.planet_4n.seg_idx, 'reload: the planet clock continues (no restart, no re-roll)', `${saved.planet_4n.world_ms} -> ${s9.planet.world_ms} seg ${s9.planet.seg_idx}`);
  const sp9 = saved.ecosystem?.pods?.[readyId] ?? {};
  check(s9.eco.pods[readyId].status === sp9.status && (sp9.status !== 'recovering' || s9.eco.pods[readyId].recover_ms <= sp9.recover_ms), 'reload: the harvested pod keeps its saved state', JSON.stringify({ saved: sp9, now: s9.eco.pods[readyId] }));
  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 5).join(' | '));
  await context.close();
} catch (e) {
  check(false, 'playthrough ran to the end', String(e?.stack ?? e));
} finally {
  await browser.close();
}
console.log(`WEB 4N: ${total - failed}/${total} passed`);
process.exit(failed === 0 ? 0 : 1);
