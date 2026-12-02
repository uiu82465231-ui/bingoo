// Phase 4F Web verification:
//   node tests/web/web_playthrough_4f.mjs "http://127.0.0.1:8768/index.html?noenemy" out_dir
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
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));
  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.uw, null, { timeout: 180000 });
  const s1 = await page.evaluate(() => window.__starlit);
  check(!!s1.uw && Object.keys(s1.uw.equipment).length === 5, 'Web build publishes 5 Phase 4F diving gear slots', JSON.stringify(Object.keys(s1.uw.equipment)));
  check(Object.keys(s1.uw.nodes).length === 7, 'Web build publishes 7 underwater resource nodes', String(Object.keys(s1.uw.nodes).length));
  check(s1.uw.oxygen === 100 && s1.uw.diving === false, 'Initial oxygen=100, diving=false', `${s1.uw.oxygen} ${s1.uw.diving}`);
  // Press K to save SaveV3 with underwater block, then reload page and verify persistence
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1200);
  const savedRaw = await page.evaluate(() => localStorage.getItem('STARLiT/user://starlit_1b_save.json'));
  const savedObj = savedRaw ? JSON.parse(savedRaw) : null;
  check(!!savedObj && !!savedObj.underwater && Object.keys(savedObj.underwater.equipment).length === 5, 'SaveV3 in localStorage persists underwater block');
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.uw, null, { timeout: 180000 });
  const s2 = await page.evaluate(() => window.__starlit);
  check(!!s2.uw && s2.uw.oxygen === 100, 'Reload restores Phase 4F underwater state cleanly');
  await page.screenshot({ path: `${outDir}/web_4f_verified.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB 4F FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
