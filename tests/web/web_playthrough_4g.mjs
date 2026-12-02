// Phase 4G Web verification:
//   node tests/web/web_playthrough_4g.mjs "http://127.0.0.1:8769/index.html?noenemy" out_dir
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
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.guardians, null, { timeout: 180000 });
  const s1 = await page.evaluate(() => window.__starlit);
  check(!!s1.guardians && Object.keys(s1.guardians.records || {}).length === 3, 'Web build publishes 3 Phase 4G Planet Guardians', JSON.stringify(Object.keys(s1.guardians?.records || {})));
  check(s1.guardians.weapon_tier === 1 && s1.guardians.armor_tier === 0, 'Initial weapon_tier=1, armor_tier=0', `${s1.guardians.weapon_tier}/${s1.guardians.armor_tier}`);
  check(Array.isArray(s1.guardians.cores) && s1.guardians.cores.length === 0 && s1.guardians.nav_core_activated === false, 'Initial cores=0/3, nav_core_activated=false', `${s1.guardians.cores?.length}`);
  // Save SaveV3 with guardians block, reload, and verify persistence
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(1200);
  const savedRaw = await page.evaluate(() => localStorage.getItem('STARLiT/user://starlit_1b_save.json'));
  const savedObj = savedRaw ? JSON.parse(savedRaw) : null;
  check(!!savedObj && !!savedObj.guardians && Object.keys(savedObj.guardians.records || {}).length === 3, 'SaveV3 in localStorage persists guardians block');
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.guardians, null, { timeout: 180000 });
  const s2 = await page.evaluate(() => window.__starlit);
  check(!!s2.guardians && Object.keys(s2.guardians.records || {}).length === 3, 'Reload restores Phase 4G guardians state cleanly');
  await page.screenshot({ path: `${outDir}/web_4g_verified.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB 4G FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
