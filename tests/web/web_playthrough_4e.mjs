// Phase 4E Web verification:
//   node tests/web/web_playthrough_4e.mjs "http://127.0.0.1:8767/index.html?noenemy" out_dir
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
  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.eco, null, { timeout: 180000 });
  const s1 = await page.evaluate(() => window.__starlit);
  check(!!s1.eco && Object.keys(s1.eco.pods).length === 4, 'Web build publishes 4 Phase 4E pollen pods', JSON.stringify(Object.keys(s1.eco.pods)));
  check(typeof s1.eco.weather_ms === 'number' && Number.isInteger(s1.eco.weather_ms), 'weather_ms is a whole integer', String(s1.eco.weather_ms));
  // Wait 2s and confirm weather_ms advances smoothly in Web runtime
  await page.waitForTimeout(2200);
  const s2 = await page.evaluate(() => window.__starlit);
  check(s2.eco.weather_ms !== s1.eco.weather_ms, 'Wetland weather clock advances on Web', `${s1.eco.weather_ms} -> ${s2.eco.weather_ms}`);
  // Press K to save SaveV3 with ecosystem block, then reload page and confirm persistence
  // Focus the game canvas first (a key press before any click can be lost), then
  // poll for the save: on a slow CI runner the write can take longer than 1.2 s.
  await page.mouse.click(640, 690);
  await page.waitForTimeout(400);
  await page.keyboard.press('KeyK');
  try {
    await page.waitForFunction(() => !!localStorage.getItem('STARLiT/user://starlit_1b_save.json'), null, { timeout: 30000 });
  } catch {}
  const savedRaw = await page.evaluate(() => localStorage.getItem('STARLiT/user://starlit_1b_save.json'));
  const savedObj = savedRaw ? JSON.parse(savedRaw) : null;
  check(!!savedObj && !!savedObj.ecosystem && Object.keys(savedObj.ecosystem.pods).length === 4, 'SaveV3 in localStorage persists ecosystem block');
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.eco, null, { timeout: 180000 });
  const s3 = await page.evaluate(() => window.__starlit);
  check(!!s3.eco && Object.keys(s3.eco.pods).length === 4, 'Reload restores Phase 4E ecosystem cleanly');
  await page.screenshot({ path: `${outDir}/web_4e_verified.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB 4E FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
