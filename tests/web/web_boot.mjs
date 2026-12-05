// Web boot check (replaces the 1A-era web_smoke.mjs for the main game):
//   node tests/web/web_boot.mjs "http://localhost:8000/index.html?noenemy" out_dir
// Fresh profile, new game: waits for the published debug state, checks the
// explorer stands on the ship in the idle pose, takes a screenshot and fails
// on any console error.
import { createRequire } from 'node:module';
import { existsSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const errors = [];
let failed = 0;
const check = (ok, name, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};
const findBrowser = () => {
  const candidates = [
    process.env.CHROMIUM_EXECUTABLE_PATH,
    'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
    'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
  ].filter(Boolean);
  return candidates.find((p) => existsSync(p));
};
const executablePath = findBrowser();
const browser = await chromium.launch({
  ...(executablePath ? { executablePath } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
try {
  const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
  // SwiftShader renders ~1-2 fps; a screenshot waits for a frame, which can take
  // longer than Playwright's 30 s action default on a slow CI runner.
  page.setDefaultTimeout(120000);
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));
  const t0 = Date.now();
  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit, null, { timeout: 300000 });
  check(true, 'game boots and publishes state', `${((Date.now() - t0) / 1000).toFixed(0)} s`);
  await page.waitForTimeout(8000);
  const s = await page.evaluate(() => window.__starlit);
  check(s.location === 'ship' && s.anim === 'idle', 'explorer idle on the ship', `${s.location} ${s.anim}`);
  check(s.pet === 'ship', 'Lumen rests on the ship', s.pet);
  await page.screenshot({ path: `${outDir}/web_boot.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB BOOT FAILED ${failed} of 4`);
process.exit(failed ? 1 : 0);
