// Phase 4M screenshot capture (Web build, SwiftShader; for review, not a test).
//   node tools/qa/capture_4m_screens.mjs "http://127.0.0.1:8790/index.html?noenemy" docs/screenshots/4m
// Loads tests/fixtures/saves/save_v3_4m_web.json and writes 4m_*.jpg: the factory line, power links and the
// cargo drone, every Industry tab at 1280x720, key tabs at 960x540 and 1920x1080, Build Mode categories,
// search and the LOCKED ghost, research running.
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from '../../tests/web/wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8790/index.html?noenemy';
const out = process.argv[3] ?? 'docs/screenshots/4m';
mkdirSync(out, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const fixture = readFileSync(new URL('../../tests/fixtures/saves/save_v3_4m_web.json', import.meta.url), 'utf8');
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const S = (p) => p.evaluate(() => window.__starlit);
const ready = () => !!window.__starlit && !!window.__starlit.industry_4m;
let n = 0;
const shot = async (p, name) => {
  await p.waitForTimeout(600);
  n++;
  await p.screenshot({ path: `${out}/4m_${String(n).padStart(2, '0')}_${name}.jpg`, quality: 82 });
  console.log('shot', n, name);
};
const btn = async (p, name) => {
  try { await p.waitForFunction((k) => !!window.__starlit.phase4j_ui?.comp_buttons?.[k], name, { timeout: 8000 }); } catch { console.log('no button', name); return false; }
  const b = (await S(p)).phase4j_ui.comp_buttons[name];
  const k = p.viewportSize().width / 1280;
  await p.mouse.click(b[0] * k, b[1] * k);
  await p.waitForTimeout(600);
  return true;
};
const walkTo = async (p, x, z, tol = 0.5) => {
  for (let i = 0; i < 40; i++) {
    const s = await S(p);
    const dx = x - s.pos[0], dz = z - s.pos[2];
    if (Math.hypot(dx, dz) < tol) return;
    await walkStep(p, dx, dz);
    await p.waitForTimeout(80);
  }
};
const open = async (w, h) => {
  const ctx = await browser.newContext({ viewport: { width: w, height: h } });
  const p = await ctx.newPage();
  await p.goto(url);
  await p.waitForFunction(ready, null, { timeout: 180000 });
  await p.evaluate(([k, v]) => localStorage.setItem(k, v), [SAVE_KEY, fixture]);
  await p.reload();
  await p.waitForFunction(ready, null, { timeout: 180000 });
  await p.mouse.click(w / 2, h - 30);
  try { await p.waitForFunction(() => (window.__starlit.industry_4m.buildings ?? 0) >= 13, null, { timeout: 30000 }); } catch {}
  await p.waitForTimeout(1500);
  return [ctx, p];
};
const TABS = ['overview', 'production', 'logistics', 'power', 'storage', 'workers', 'drones', 'research'];

try {
  let [ctx, p] = await open(1280, 720);
  const ind = (await S(p)).industry_4m;
  const ents = Object.entries(ind.ents ?? {}).map(([sid, e]) => ({ sid, ...e }));
  const stores = ents.filter((e) => e.mid === 'industrial_storage').sort((a, b) => a.pos[0] - b.pos[0]);
  // Feed the line with real E so it runs while we shoot.
  if (stores[0]) {
    await walkTo(p, stores[0].pos[0] - 1.6, stores[0].pos[2], 0.3);
    await p.keyboard.press('KeyE');
    await p.waitForTimeout(800);
  }
  await shot(p, 'factory_line_input');
  const crusher = ents.find((e) => e.mid === 'ore_crusher');
  if (crusher) await walkTo(p, crusher.pos[0], crusher.pos[2] + 2.6);
  await p.waitForTimeout(6000);
  await shot(p, 'crusher_working_belts');
  const gen = ents.find((e) => e.mid === 'biofuel_generator');
  if (gen) await walkTo(p, gen.pos[0] - 1.5, gen.pos[2] + 1.5);
  await shot(p, 'power_generator_battery_links');
  const st = ents.find((e) => e.mid === 'cargo_drone_station');
  if (st) await walkTo(p, st.pos[0] - 2, st.pos[2] + 2);
  await p.waitForTimeout(4000);
  await shot(p, 'cargo_drone_station');
  const rs = ents.find((e) => e.mid === 'research_station');
  if (rs) await walkTo(p, rs.pos[0] - 1.8, rs.pos[2]);
  await shot(p, 'research_station_prompt');

  // Industry window, all 8 tabs at 1280x720.
  await p.keyboard.press('Digit8');
  await p.waitForTimeout(900);
  for (const tb of TABS) {
    await btn(p, `Act_ind_tab_${tb}`);
    await shot(p, `tab_${tb}_1280`);
  }
  if (await btn(p, 'Act_ind_rstart_bio-tech-1')) await shot(p, 'research_running');
  await p.keyboard.press('Escape');
  await p.waitForTimeout(600);

  // Build Mode: categories, search, LOCKED ghost.
  await p.keyboard.press('KeyB');
  await p.waitForTimeout(800);
  await shot(p, 'build_all');
  for (const want of ['power', 'logistics', 'production']) {
    for (let i = 0; i < 10 && (await S(p)).outpost_ui.category !== want; i++) {
      await p.keyboard.press('Digit9');
      await p.waitForTimeout(300);
    }
    await shot(p, `build_category_${want}`);
  }
  await p.keyboard.press('Digit0');
  await p.waitForTimeout(400);
  await p.keyboard.type('crush', { delay: 120 });
  await shot(p, 'build_search_crush');
  await p.keyboard.press('Escape');
  await p.waitForTimeout(400);
  await p.keyboard.press('Digit0');
  await p.waitForTimeout(400);
  await p.keyboard.type('ancient', { delay: 120 });
  await p.keyboard.press('Enter');
  await shot(p, 'build_locked_ghost');
  await p.keyboard.press('Escape');
  await p.keyboard.press('KeyB');
  await ctx.close();

  for (const [w, h] of [[960, 540], [1920, 1080]]) {
    [ctx, p] = await open(w, h);
    await p.keyboard.press('Digit8');
    await p.waitForTimeout(900);
    for (const tb of ['overview', 'production', 'power', 'research']) {
      await btn(p, `Act_ind_tab_${tb}`);
      await shot(p, `tab_${tb}_${w}`);
    }
    await ctx.close();
  }
} finally {
  await browser.close();
}
console.log('screens', n);
