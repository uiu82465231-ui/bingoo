// Phase 4L-II screenshot capture (Web build, SwiftShader; for review, not a test).
//   node tools/qa/capture_4l2_screens.mjs "http://127.0.0.1:8791/index.html?noenemy" docs/screenshots
// Loads tests/fixtures/saves/save_v3_4l2_web.json and writes 4l2_*.jpg: the habitat camp with
// workers, every Companion tab at 1280x720, Evolution/Habitat/Work at 960x540 and 1920x1080,
// riding, the Feeding Station prompt, Build Mode with the habitat modules.
import { createRequire } from 'node:module';
import { mkdirSync, readFileSync } from 'node:fs';
import { walkStep } from '../../tests/web/wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8791/index.html?noenemy';
const out = process.argv[3] ?? 'docs/screenshots';
mkdirSync(out, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const fixture = readFileSync(new URL('../../tests/fixtures/saves/save_v3_4l2_web.json', import.meta.url), 'utf8');
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const S = (p) => p.evaluate(() => window.__starlit);
const ready = () => !!window.__starlit && !!window.__starlit.companions_4l;
const shot = async (p, name) => { await p.waitForTimeout(500); await p.screenshot({ path: `${out}/${name}.jpg`, quality: 82 }); console.log('shot', name); };
const tab = async (p, id) => {
  try { await p.waitForFunction((n) => !!window.__starlit.phase4j_ui?.comp_buttons?.[n], `Act_tab_${id}`, { timeout: 8000 }); } catch { return; }
  const b = (await S(p)).phase4j_ui.comp_buttons[`Act_tab_${id}`];
  // Button centres are in the 1280x720 logical canvas (canvas_items stretch, keep aspect).
  const k = p.viewportSize().width / 1280;
  await p.mouse.click(b[0] * k, b[1] * k);
  await p.waitForTimeout(500);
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
  try { await p.waitForFunction(() => (window.__starlit.companions_4l.workers ?? []).length >= 2, null, { timeout: 30000 }); } catch {}
  await p.waitForTimeout(1500);
  return [ctx, p];
};

try {
  let [ctx, p] = await open(1280, 720);
  await shot(p, '4l2_01_habitat_workers');
  await p.keyboard.press('KeyH');
  await p.waitForTimeout(800);
  await shot(p, '4l2_02_tab_overview');
  const tabs = ['evolution', 'breeding', 'habitat', 'work', 'equipment', 'history', 'codex'];
  for (let i = 0; i < tabs.length; i++) {
    await tab(p, tabs[i]);
    await shot(p, `4l2_${String(i + 3).padStart(2, '0')}_tab_${tabs[i]}_1280`);
  }
  await p.keyboard.press('Escape');
  await p.waitForTimeout(600);
  for (let i = 0; i < 5; i++) {
    const a = (await S(p)).companions_4l.actor_pos;
    const q = (await S(p)).pos;
    if (a && Math.hypot(a[0] - q[0], a[2] - q[2]) > 1.8) await walkStep(p, a[0] - q[0], a[2] - q[2]);
    await p.waitForTimeout(250);
    await p.keyboard.press('KeyE');
    await p.waitForTimeout(800);
    if ((await S(p)).companions_4l.riding) break;
  }
  for (let i = 0; i < 3; i++) await walkStep(p, 2.0, 0.0);
  await shot(p, '4l2_10_riding_terra_shellback');
  await p.keyboard.press('KeyE');
  await p.waitForTimeout(600);
  for (let i = 0; i < 24; i++) {
    const q = (await S(p)).pos;
    const dx = 2.6 - q[0];
    const dz = 4.4 - q[2];
    if (Math.hypot(dx, dz) < 0.4) break;
    await walkStep(p, dx, dz);
    await p.waitForTimeout(80);
  }
  await shot(p, '4l2_11_feeding_station_prompt');
  await p.keyboard.press('KeyB');
  await p.waitForTimeout(900);
  // Tab cycles modules; the habitat modules come after the outpost modules.
  for (let i = 0; i < 14; i++) {
    if (((await S(p)).outpost_ui?.selected_module ?? '') === 'creature_habitat') break;
    await p.keyboard.press('Tab');
    await p.waitForTimeout(250);
  }
  await shot(p, '4l2_12_build_mode_habitats');
  await p.keyboard.press('KeyB');
  await ctx.close();

  for (const [w, h, tag, n0] of [[960, 540, '960', 13], [1920, 1080, '1920', 16]]) {
    [ctx, p] = await open(w, h);
    await p.keyboard.press('KeyH');
    await p.waitForTimeout(800);
    let n = n0;
    for (const id of ['evolution', 'habitat', 'work']) {
      await tab(p, id);
      await shot(p, `4l2_${String(n++).padStart(2, '0')}_tab_${id}_${tag}`);
    }
    await ctx.close();
  }
} finally {
  await browser.close();
}
