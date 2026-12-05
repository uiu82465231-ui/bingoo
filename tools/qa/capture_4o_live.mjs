// Phase 4O screenshot 24 + live check: boot the deployed Web build, real [F3], read the SHA,
// a short real WASD walk, zero console errors.
//   node tools/qa/capture_4o_live.mjs <url> <out.png> [expected_sha]
// <url> is the live site (https://uiu82465231-ui.github.io/bingoo/index.html) or, where that host
// is not reachable, the gh-pages tree served locally (byte-identical to what is deployed).
import { createRequire } from 'node:module';
import { walkStep } from '../../tests/web/wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'https://uiu82465231-ui.github.io/bingoo/index.html';
const out = process.argv[3] ?? 'docs/screenshots/4o/4o_24_live_f3_sha.png';
const want = process.argv[4] ?? '';
const errors = [];
let failed = 0;
const check = (ok, name, detail = '') => { if (!ok) failed++; console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`); };
const browser = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
try {
  const page = await (await browser.newContext({ viewport: { width: 1280, height: 720 } })).newPage();
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.build_sha, null, { timeout: 180000 });
  await page.mouse.click(640, 690);
  const info = await page.evaluate(async () => (await fetch('build-info.json', { cache: 'no-store' })).json());
  const s0 = await page.evaluate(() => window.__starlit);
  check(!want || (info.sha === want && s0.build_sha === want), 'build-info.json and the game report the expected SHA', `${info.sha} / ${s0.build_sha}`);
  const p0 = s0.pos;
  for (let i = 0; i < 6; i++) await walkStep(page, 1.2, 0);
  const s1 = await page.evaluate(() => window.__starlit);
  check(Math.hypot(s1.pos[0] - p0[0], s1.pos[2] - p0[2]) > 0.5, 'real WASD moves the explorer on the start route', `${p0} -> ${s1.pos}`);
  check(!!s1.civ_4o && s1.civ_4o.credits !== undefined, 'Phase 4O systems are live (civ_4o state present)');
  await page.keyboard.press('F3');
  await page.waitForTimeout(2500);
  await page.evaluate((t) => {
    const d = document.createElement('div');
    d.style.cssText = 'position:fixed;left:0;right:0;bottom:0;padding:3px 8px;font:12px monospace;color:#cfe;background:rgba(5,8,20,.78);z-index:99;pointer-events:none';
    d.textContent = t;
    document.body.appendChild(d);
  }, `4o_24_live_f3_sha · deployed build ${info.short_sha} (${info.branch}, built ${info.built_at}) · seed ${s1.frontier?.world_seed ?? '-'} · pos (${s1.pos.map((v) => v.toFixed(1)).join(', ')}) · ${url.replace(/\?.*$/, '')}`);
  await page.screenshot({ path: out });
  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
} catch (e) {
  check(false, 'live check ran to the end', String(e));
} finally {
  await browser.close();
}
process.exit(failed ? 1 : 0);
