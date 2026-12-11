// Phase 4M Web Playthrough QA (industrial automation), real keys and mouse:
//   1. Boot, real [K] save, then load the committed 4M fixture save
//      (tests/fixtures/saves/save_v3_4m_web.json: research done up to
//      Robotics I, a crusher line on a fuelled generator + battery, a Research
//      Station with Bio-Tech I materials, a cargo drone routed between storages)
//   2. The factory and its research come back on Web
//   3. Real [E] at the input storage loads 12 Cyan Ore from the bag
//   4. The line runs in game time: fragments crafted, the drone flies
//   5. Real [8] opens the Industry window; real clicks on all 8 tabs with no
//      click-through; Production "Turn off/on" and Research "Start" by click
//   6. Build Mode: real [B], [9] category, [0] search typed "crush" (letters do
//      not trigger hotkeys), Esc clears it
//   7. Real [K] save -> reload keeps the factory, research and drone
//   8. Zero console/page errors
import { createRequire } from 'node:module';
import { existsSync, mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8789/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const FIXTURE = new URL('../fixtures/saves/save_v3_4m_web.json', import.meta.url);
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
const IND = async (page) => (await S(page)).industry_4m;
const waitFor = async (page, fn, arg, timeout = 15000) => {
  try { await page.waitForFunction(fn, arg, { timeout }); return true; } catch { return false; }
};
const ready = () => !!window.__starlit && !!window.__starlit.industry_4m;
const reloadAt = async (page) => {
  await page.reload();
  await page.waitForFunction(ready, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  await page.waitForTimeout(600);
};
const walkTo = async (page, x, z, tol = 0.6, steps = 40) => {
  for (let i = 0; i < steps; i++) {
    const s = await S(page);
    const dx = x - s.pos[0];
    const dz = z - s.pos[2];
    if (Math.hypot(dx, dz) < tol) return true;
    await walkStep(page, dx, dz);
    await page.waitForTimeout(80);
  }
  const s = await S(page);
  return Math.hypot(x - s.pos[0], z - s.pos[2]) < tol;
};
// Wait for a UI button to exist, be enabled, and hold a steady screen position across two frames
// (prevents clicking mid-layout right after a tab switch on slow SwiftShader CI runners).
const steadyBtn = async (page, name, timeout = 10000) => {
  const end = Date.now() + timeout;
  let last = null;
  while (Date.now() < end) {
    const b = (await S(page))?.phase4j_ui?.comp_buttons?.[name];
    if (b && !b[2]) {
      if (last && Math.hypot(b[0] - last[0], b[1] - last[1]) < 2.0) return b;
      last = b;
    } else {
      last = null;
    }
    await page.waitForTimeout(250);
  }
  return null;
};
const clickBtn = async (page, name, timeout = 10000) => {
  const b = await steadyBtn(page, name, timeout);
  if (!b) return false;
  await page.mouse.click(b[0], b[1]);
  await page.waitForTimeout(250);
  return true;
};
const switchIndTab = async (page, tab, timeout = 10000) => {
  for (let i = 0; i < 3; i++) {
    if ((await S(page))?.phase4j_ui?.ind_tab === tab) return true;
    const ok = await clickBtn(page, `Act_ind_tab_${tab}`, timeout);
    if (ok && await waitFor(page, (t) => window.__starlit.phase4j_ui?.ind_tab === t, tab, 4000)) return true;
  }
  return (await S(page))?.phase4j_ui?.ind_tab === tab;
};
const bagCount = (s, id) => (s.bag ?? []).filter((x) => x.item_id === id).reduce((a, x) => a + x.count, 0);
const byMid = (ind, mid) => Object.entries(ind.ents ?? {}).filter(([, e]) => e.mid === mid).map(([sid, e]) => ({ sid, ...e }));
const dash = (sid) => sid.replaceAll('_', '-');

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

  // 1-2. Fixture loaded.
  await waitFor(page, () => (window.__starlit.industry_4m.buildings ?? 0) >= 13, null, 30000);
  const i1 = await IND(page);
  check(i1.buildings >= 13 && (i1.research_done ?? []).includes('robotics_1') && (i1.drones ?? []).length === 1,
    '4M save loads on Web (factory, research, drone)', `buildings=${i1.buildings} research=${JSON.stringify(i1.research_done)} drones=${(i1.drones ?? []).length}`);
  check(i1.nodes_shown >= 13, 'factory visuals spawned', `nodes=${i1.nodes_shown}`);

  // 3. Real E at the input storage.
  const stores = byMid(i1, 'industrial_storage').sort((a, b) => a.pos[0] - b.pos[0]);
  const src = stores[0];
  // The fixture spawns the explorer on the Frontier floor 1.6 m west of the storage (clear line of sight, inside its range); otherwise approach until its prompt shows. Presses last at least 300 ms: at ~2 fps (slow CI runner,
  // SwiftShader) a shorter press starts and ends inside one frame and the explorer never moves.
  // Within 0.6 m of a point 1.6 m west of the centre is inside the 2.4 m interact range.
  for (let i = 0; i < 60; i++) {
    const s = await S(page);
    const dx = src.pos[0] - 1.6 - s.pos[0];
    const dz = src.pos[2] - s.pos[2];
    if ((s.prompt ?? '').startsWith('Industrial Storage')) break;
    const d = Math.hypot(dx, dz);
    const k = d > 0.01 ? Math.max(1, 1.6 / d) : 1;
    await walkStep(page, dx * k, dz * k);
    await page.waitForTimeout(250);
  }
  await page.waitForTimeout(400);
  const pr = (await S(page)).prompt ?? '';
  await page.keyboard.press('KeyE');
  await waitFor(page, (sid) => (window.__starlit.bag ?? []).filter((x) => x.item_id === 'ore_cyan').reduce((a, x) => a + x.count, 0) === 0
    && (window.__starlit.industry_4m.ents[sid]?.items?.ore_cyan ?? 0) >= 10, src.sid, 10000);
  const s3 = await S(page);
  check(bagCount(s3, 'ore_cyan') === 0 && (s3.industry_4m.ents[src.sid].items.ore_cyan ?? 0) >= 10,
    'Real [E] loads Cyan Ore from the bag into the input storage', `prompt=${pr} bag=${bagCount(s3, 'ore_cyan')} store=${JSON.stringify(s3.industry_4m.ents[src.sid].items)}`);
  await page.screenshot({ path: `${outDir}/web_4m_factory.png` });

  // 4. Game time: fragments crafted (6 s per craft; SwiftShader runs game time slower).
  const states = new Set();
  let crafted = 0;
  for (let i = 0; i < 240 && crafted < 2; i++) {
    await page.waitForTimeout(1000);
    const ii = await IND(page);
    crafted = ii.crafted;
    for (const d of ii.drones ?? []) states.add(d.state);
  }
  check(crafted >= 2, 'the crusher line crafts on Web', `crafted=${crafted}`);
  const crusher = byMid(await IND(page), 'ore_crusher')[0];
  check(crusher && ['Working', 'Waiting for Input', 'Low Power', 'Output Full'].includes(crusher.status), 'crusher shows a real status', crusher?.status);

  // 5. Industry window with real clicks.
  const before = (await S(page)).pos;
  await page.keyboard.press('Digit8');
  const opened = await waitFor(page, () => window.__starlit.phase4j_ui?.tab === 'industry', null, 8000);
  check(opened, 'Real [8] opens the Industry window');
  const tabs = ['overview', 'production', 'logistics', 'power', 'storage', 'workers', 'drones', 'research'];
  let tabsOk = 0;
  const tabBad = [];
  for (const tb of tabs) {
    const ok = await switchIndTab(page, tb);
    const now = await S(page);
    if (ok && now.phase4j_ui.ind_tab === tb) tabsOk++;
    else tabBad.push(`${tb}(${ok ? 'clicked' : 'no button'}, tab=${now.phase4j_ui.ind_tab})`);
    await page.screenshot({ path: `${outDir}/web_4m_tab_${tb}.png` });
  }
  check(tabsOk === tabs.length, 'Real clicks open all 8 Industry tabs', `${tabsOk}/8 ${tabBad.join(' ')}`);
  await switchIndTab(page, 'production');
  // State-synchronized toggle: wait for steady button coordinates, click once per attempt, wait for enabled state.
  const toggleTo = async (want) => {
    for (let i = 0; i < 3; i++) {
      if ((await IND(page)).ents[crusher.sid]?.enabled === want) return true;
      if (!(await clickBtn(page, `Act_ind_toggle_${dash(crusher.sid)}`))) continue;
      if (await waitFor(page, ([sid, w]) => window.__starlit.industry_4m.ents[sid]?.enabled === w, [crusher.sid, want], 10000)) return true;
    }
    return (await IND(page)).ents[crusher.sid]?.enabled === want;
  };
  const offOk = await toggleTo(false);
  const off = (await IND(page)).ents[crusher.sid];
  await toggleTo(true);
  const on = (await IND(page)).ents[crusher.sid];
  check(offOk && off.enabled === false && on.enabled === true, 'Production tab: real clicks turn the crusher off and on', `off=${off.enabled} on=${on.enabled}`);
  await switchIndTab(page, 'research');
  // State-synchronized Research start: steady enabled button click, then wait for research_active.
  let rs = false;
  let ra = false;
  for (let i = 0; i < 3 && !ra; i++) {
    if (!(await clickBtn(page, 'Act_ind_rstart_bio-tech-1'))) continue;
    rs = true;
    ra = await waitFor(page, () => window.__starlit.industry_4m.research_active === 'bio_tech_1', null, 10000);
  }
  if (rs && !ra) ra = await waitFor(page, () => window.__starlit.industry_4m.research_active === 'bio_tech_1', null, 10000);
  const rd = await S(page);
  const rStation = byMid(rd.industry_4m, 'research_station')[0] ?? Object.values(rd.industry_4m.ents ?? {}).find((e) => String(e.mid).includes('research'));
  check(rs && ra, 'Research tab: a real click starts Bio-Tech I (materials in the station)',
    `btn=${JSON.stringify(rd.phase4j_ui?.comp_buttons?.['Act_ind_rstart_bio-tech-1'])} open=${rd.phase4j_ui?.open} tab=${rd.phase4j_ui?.ind_tab} active=${rd.industry_4m.research_active} station=${JSON.stringify(rStation)} world_ms=${rd.planet?.world_ms}`);
  await page.screenshot({ path: `${outDir}/web_4m_research_running.png` });
  const after = (await S(page)).pos;
  check(Math.hypot(after[0] - before[0], after[2] - before[2]) < 0.3, 'No click-through while clicking the window');
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.phase4j_ui?.open === false, null, 8000);

  // 6. Build Mode categories and search with real keys.
  await page.keyboard.press('KeyB');
  await waitFor(page, () => window.__starlit.outpost_ui?.build_mode === true, null, 5000);
  const c0 = (await S(page)).outpost_ui.category;
  await page.keyboard.press('Digit9');
  await waitFor(page, (c) => window.__starlit.outpost_ui?.category !== c, c0, 5000);
  const c1 = (await S(page)).outpost_ui.category;
  check(c0 !== c1, 'Real [9] changes the Build Mode category', `${c0} -> ${c1}`);
  await page.keyboard.press('Digit0');
  await waitFor(page, () => window.__starlit.outpost_ui?.search_active === true, null, 5000);
  await page.keyboard.type('crush', { delay: 80 });
  await waitFor(page, () => window.__starlit.outpost_ui?.search === 'crush' && window.__starlit.outpost_ui?.selected_module === 'ore_crusher', null, 8000);
  const sS = await S(page);
  check(sS.outpost_ui.search === 'crush' && sS.outpost_ui.selected_module === 'ore_crusher' && sS.phase4j_ui.open === false,
    'Typed search "crush" finds the Ore Crusher (letters are not hotkeys)', JSON.stringify(sS.outpost_ui));
  await page.screenshot({ path: `${outDir}/web_4m_build_search.png` });
  await page.keyboard.press('Escape');
  await waitFor(page, () => window.__starlit.outpost_ui?.search === '', null, 5000);
  check((await S(page)).outpost_ui.search === '', 'Esc clears the search');
  await page.keyboard.press('KeyB');
  await waitFor(page, () => window.__starlit.outpost_ui?.build_mode === false, null, 5000);

  // Drone: it has flown by now, or is waiting at the station for fragments.
  for (let i = 0; i < 120 && !states.has('Flying') && !states.has('Loading'); i++) {
    await page.waitForTimeout(1000);
    for (const d of (await IND(page)).drones ?? []) states.add(d.state);
  }
  check(states.has('Flying') || states.has('Loading'), 'the cargo drone works its route on Web', [...states].join(','));

  // 7. Save -> reload.
  const pre = await IND(page);
  await page.keyboard.press('KeyK');
  await waitFor(page, () => (window.__starlit.toast ?? '').includes('Game saved'), null, 20000);
  await page.waitForTimeout(500);
  await reloadAt(page);
  await waitFor(page, () => (window.__starlit.industry_4m.buildings ?? 0) >= 13, null, 30000);
  const post = await IND(page);
  check(post.buildings === pre.buildings && post.research_active === 'bio_tech_1' && (post.drones ?? []).length === 1,
    'Save -> reload keeps the factory, the running research and the drone', `buildings=${post.buildings} research=${post.research_active}`);

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB PHASE 4M QA FAILED ${failed} of ${total}`);
process.exit(failed ? 1 : 0);
