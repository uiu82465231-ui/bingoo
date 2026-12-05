// Phase 4N screenshot set from the real Web export (real keys and clicks only).
//   node tools/qa/capture_4n_screens.mjs <url> <outDir> <fixtureDir>
// <fixtureDir> holds fx_marsh.json, fx_growbed.json, fx_factory_on.json and
// fx_factory_off.json, written by tools/qa/make_save_fixture_4n.gd (modes of
// the same name). Each shot gets a caption bar (seed, position, game time,
// light, weather, build SHA), drawn by a DOM overlay only while capturing.
// Results: <outDir>/*.png plus captions.json. QA_SHA=<sha> names the commit of a
// local export (its build-info says "local"). ONLY=marsh|growbed|factory runs one part.
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { walkStep } from '../../tests/web/wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8791/index.html?noenemy';
const outDir = process.argv[3] ?? 'docs/screenshots/4n';
const fxDir = process.argv[4] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const captions = {};
const errors = [];
const browser = await chromium.launch({
  ...(process.env.CHROMIUM_EXECUTABLE_PATH && existsSync(process.env.CHROMIUM_EXECUTABLE_PATH) ? { executablePath: process.env.CHROMIUM_EXECUTABLE_PATH } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const S = (page) => page.evaluate(() => window.__starlit);
const ready = () => !!window.__starlit && !!window.__starlit.planet && window.__starlit.planet.world_ms !== undefined;
// Node-side poll: a predicate that throws (state briefly missing) counts as "not yet".
const waitFor = async (page, fn, arg, timeout = 15000) => {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    try { if (await page.evaluate(fn, arg)) return true; } catch { /* not yet */ }
    await page.waitForTimeout(400);
  }
  return false;
};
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
  return false;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);

async function shot(page, name, note) {
  const s = await S(page);
  const p = s.planet;
  const cap = `seed ${p.seed} · pos (${s.pos.map((v) => v.toFixed(1)).join(', ')}) · game ${(p.world_ms / 1000).toFixed(1)} s · ${p.light} · ${p.season} d${p.season_day} · ${p.kind}/${p.phase} · SHA ${process.env.QA_SHA || s.build_short_sha || 'local'}${note ? ' · ' + note : ''}`;
  await page.evaluate((t) => {
    let d = document.getElementById('qa-cap');
    if (!d) {
      d = document.createElement('div');
      d.id = 'qa-cap';
      d.style.cssText = 'position:fixed;left:0;right:0;bottom:0;padding:3px 8px;font:12px monospace;color:#cfe;background:rgba(5,8,20,.78);z-index:99;pointer-events:none';
      document.body.appendChild(d);
    }
    d.textContent = t;
  }, cap);
  await page.screenshot({ path: `${outDir}/${name}.png` });
  await page.evaluate(() => document.getElementById('qa-cap')?.remove());
  captions[`${name}.png`] = cap;
  console.log(`${name}: ${cap}`);
}

async function load(page, fx) {
  await page.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, readFileSync(`${fxDir}/${fx}`, 'utf8')]);
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(1500);
}

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.keyboard.press('KeyK');
  await waitFor(page, (k) => !!localStorage.getItem(k), SAVE_KEY, 20000);

  const only = process.env.ONLY ?? '';
  if (!only || only === 'marsh') {
  // A. Marsh before / during / after the spore wind (explorer stands still: same camera).
  await load(page, 'fx_marsh.json');
  await shot(page, '4n_marsh_1_before', 'calm, pods closed');
  await waitFor(page, () => window.__starlit.planet.phase === 'forecast', null, 120000);
  await page.waitForTimeout(3000);
  await shot(page, '4n_marsh_2_forecast', 'forecast: reeds lean, first motes');
  await waitFor(page, () => window.__starlit.planet.weather === 'spore_wind', null, 120000);
  await waitFor(page, () => Object.values(window.__starlit.eco.pods).some((p) => p.status === 'ready'), null, 90000);
  await page.waitForTimeout(1500);
  await shot(page, '4n_marsh_3_during', 'spore wind: moths feed, open pods glow mint');
  // Game time runs slower than wall time under SwiftShader: allow a long wait.
  await waitFor(page, () => window.__starlit.planet.phase === 'calm', null, 900000);
  await page.waitForTimeout(1500);
  await shot(page, '4n_marsh_4_after', 'calm again: opened pods stay ready');

  // B. Pod harvest with the Bag count.
  const s5 = await S(page);
  const ids = Object.keys(s5.eco.pods).filter((k) => s5.eco.pods[k].status === 'ready');
  const dist = (k) => { const q = s5.points[k]; return Math.hypot(q[0] - s5.pos[0], q[2] - s5.pos[2]); };
  ids.sort((a, b) => dist(a) - dist(b));
  if (ids.length) {
    const pp = s5.points[ids[0]];
    const ax = s5.pos[0] - pp[0];
    const az = s5.pos[2] - pp[2];
    const al = Math.max(0.01, Math.hypot(ax, az));
    await walkTo(page, pp[0] + (ax / al) * 1.1, pp[2] + (az / al) * 1.1, 0.5, 120);
    const sp = (await S(page)).points_screen[ids[0]];
    await page.mouse.click(sp[0], sp[1], { button: 'right' });
    await page.waitForTimeout(600);
    await page.keyboard.press('KeyE');
    await waitFor(page, (id) => window.__starlit.eco.pods[id].status === 'recovering', ids[0], 20000);
    await page.waitForTimeout(500);
    await shot(page, '4n_pod_harvest', `pod ${ids[0]} recovering · bag pollen ${bagCount(await S(page), 'wetland_pollen')}`);
    await page.keyboard.press('KeyI');
    await waitFor(page, () => window.__starlit?.phase4j_ui?.tab === 'inventory', null, 8000);
    await shot(page, '4n_pod_harvest_bag', `Bag open · pollen ${bagCount(await S(page), 'wetland_pollen')}`);
    await page.keyboard.press('Escape');
    await waitFor(page, () => window.__starlit?.phase4j_ui?.open === false, null, 8000);
  }
  // Layout: dive (DivePanel) + F3 with the weather line, then the Bag, at three sizes.
  await page.keyboard.press('KeyV');
  await waitFor(page, () => window.__starlit.uw?.diving === true || window.__starlit.traverse === 'dive', null, 10000);
  await page.waitForTimeout(1500);
  for (const [w, h] of [[960, 540], [1280, 720], [1920, 1080]]) {
    await page.setViewportSize({ width: w, height: h });
    await page.waitForTimeout(1500);
    await page.keyboard.press('F3');
    await page.waitForTimeout(1000);
    await shot(page, `4n_layout_${w}x${h}_dive_f3`, `${w}x${h} diving: DivePanel + F3 + weather line`);
    await page.keyboard.press('F3');
    await page.keyboard.press('KeyI');
    await waitFor(page, () => window.__starlit?.phase4j_ui?.tab === 'inventory', null, 8000);
    await page.waitForTimeout(600);
    await shot(page, `4n_layout_${w}x${h}_bag`, `${w}x${h} Bag open`);
    await page.keyboard.press('Escape');
    await waitFor(page, () => window.__starlit?.phase4j_ui?.open === false, null, 8000);
  }
  await page.setViewportSize({ width: 1280, height: 720 });
  await page.keyboard.press('KeyV');

  }
  if (!only || only === 'growbed') {
  // C. Grow Bed: plant, then alien rain waters it.
  await load(page, 'fx_growbed.json');
  const bed = (s) => (s.outpost?.structures ?? []).find((x) => x.module_id === 'grow_bed');
  const b0 = bed(await S(page));
  await walkTo(page, 37.5, 5.4);
  await walkTo(page, b0.position[0] + 1.6, b0.position[2] - 0.6, 0.6);
  for (let i = 0; i < 20; i++) {
    const s = await S(page);
    if ((s.prompt ?? '').startsWith('Grow Bed')) break;
    await walkStep(page, b0.position[0] - s.pos[0], b0.position[2] - s.pos[2]);
    await page.waitForTimeout(250);
  }
  await page.keyboard.press('KeyE');
  await waitFor(page, () => (window.__starlit.outpost.structures.find((x) => x.module_id === 'grow_bed')?.grow_stage ?? 0) === 1, null, 10000);
  await shot(page, '4n_growbed_1_planted_dry', 'planted, dry (rain forecast on the HUD)');
  await waitFor(page, () => (window.__starlit.outpost.structures.find((x) => x.module_id === 'grow_bed')?.grow_stage ?? 0) >= 2, null, 120000);
  await page.waitForTimeout(2500);
  await shot(page, '4n_growbed_2_rain_watered', 'alien rain watered the open-air bed');

  }
  if (!only || only === 'factory') {
  // D. Animals near the factory: running vs on-but-unpowered (same spot, same calm weather).
  for (const mode of ['factory_on', 'factory_off']) {
    await load(page, `fx_${mode}.json`);
    await walkTo(page, 37.5, 5.4);
    await walkTo(page, 40.6, 7.6);
    await page.waitForTimeout(12000);
    const s = await S(page);
    const sb = (s.frontier_rt?.wildlife ?? []).find((w) => w.id === 'fw_0_0_0');
    const st = Object.values(s.industry_4m?.ents ?? {}).find((e) => e.mid === 'industrial_smelter')?.status;
    await shot(page, `4n_factory_${mode === 'factory_on' ? 'running' : 'stopped'}`, `smelter ${st} · shellback fw_0_0_0 ${sb?.state} at (${sb?.pos?.[0]}, ${sb?.pos?.[2]})`);
  }
  }
  await context.close();
} catch (e) {
  console.log('capture failed: ' + String(e?.stack ?? e));
} finally {
  writeFileSync(`${outDir}/captions.json`, JSON.stringify(captions, null, 2));
  console.log(`console errors: ${errors.length}${errors.length ? ' — ' + errors.slice(0, 3).join(' | ') : ''}`);
  await browser.close();
}
