#!/usr/bin/env node
// STARLiT Phase 4R Real-Input Web Playthrough QA (State-Synchronized for SwiftShader CI):
//   - Boot + Phase 4R telemetry (`window.__starlit.guardians_4r`)
//   - Real [Esc] -> real click `Menu_guardians` -> verify Guardian Arsenal, Suit Modules & Ship Energy Capsule UI
//   - Real click `Menu_back` -> `Menu_settings` -> `Menu_set_raid_mode` -> verify Raid Frequency cycles (`standard -> high`)
//   - Real [Esc] resumes gameplay -> state-synchronized WASD movement -> [K] Save -> Reload -> verify `raid_mode` persisted
//   - [F3] Diagnostics overlay screenshot + assert 0 console/page errors
// Usage:
//   node tests/web/web_playthrough_4r.mjs <url> [shotsDir]

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

function arg(name, def = '') {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : def;
}

const url = arg('--url', process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : 'http://127.0.0.1:8796/index.html?noenemy');
const shotsDir = arg('--shots', process.argv[3] && !process.argv[3].startsWith('--') ? process.argv[3] : '');
const findBrowser = () => [
  process.env.CHROMIUM_EXECUTABLE_PATH,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
].filter(Boolean).find((p) => fs.existsSync(p));
const execPath = findBrowser();

let passed = 0;
let failed = 0;
function check(ok, label, detail = '') {
  if (ok) {
    passed++;
    console.log(`  ok   ${label}`);
  } else {
    failed++;
    console.log(`  FAIL ${label}${detail ? ' — ' + detail : ''}`);
  }
}

async function waitState(page, pred, timeoutMs = 25000) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const s = await page.evaluate(() => window.__starlit || null);
    if (s && pred(s)) return s;
    await page.waitForTimeout(200);
  }
  return await page.evaluate(() => window.__starlit || null);
}

async function steadyMenuBtn(page, name) {
  for (let i = 0; i < 35; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    await page.waitForTimeout(200);
    const b = await page.evaluate((n) => (window.__starlit?.experience_4q?.buttons || {})[n] || null, name);
    if (Array.isArray(a) && Array.isArray(b) && !b[2] && Math.abs(a[0] - b[0]) < 2 && Math.abs(a[1] - b[1]) < 2 && b[0] > 0 && b[1] > 0) {
      return { x: b[0], y: b[1] };
    }
  }
  return null;
}

async function run() {
  if (shotsDir) fs.mkdirSync(shotsDir, { recursive: true });
  const browser = await chromium.launch({
    headless: true,
    ...(execPath ? { executablePath: execPath } : {}),
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'],
  });
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await ctx.newPage();
  page.setDefaultTimeout(120000);
  const errs = [];
  page.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); });
  page.on('pageerror', (e) => errs.push(String(e)));

  await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 60000 });
  const s0 = await waitState(page, (s) => Array.isArray(s.pos) && s.guardians_4r && s.experience_4q, 60000);
  check(Boolean(s0 && s0.guardians_4r && s0.guardians_4r.capsule_state === 'locked'),
    'Web 4R: booted cleanly with guardians_4r telemetry');

  // Focus canvas & open Main Menu with real [Esc]
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  await page.keyboard.press('Escape');
  const sm = await waitState(page, (s) => s.experience_4q?.menu_open === true, 12000);
  check(sm?.experience_4q?.menu_open === true && sm?.experience_4q?.screen === 'main',
    'Web 4R: [Esc] opens Main Menu overlay');

  // Navigate to Guardian Arsenal, Suit Modules & Ship Energy Capsule screen
  const bGrd = await steadyMenuBtn(page, 'Menu_guardians');
  check(Boolean(bGrd), 'Web 4R: Guardian Arsenal button visible & steady');
  if (bGrd) {
    await page.mouse.click(bGrd.x, bGrd.y);
    const sg = await waitState(page, (s) => s.experience_4q?.screen === 'guardians', 10000);
    check(sg?.experience_4q?.screen === 'guardians', 'Web 4R: opened Guardian Arsenal & Energy Capsule screen');
    if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4r_guardians.png') });
    const bBack = await steadyMenuBtn(page, 'Menu_back');
    if (bBack) {
      await page.mouse.click(bBack.x, bBack.y);
      await waitState(page, (s) => s.experience_4q?.screen === 'main', 10000);
    }
  }

  // Navigate to Settings and cycle Raid Frequency Mode (`standard -> high`)
  const bSet = await steadyMenuBtn(page, 'Menu_settings');
  check(Boolean(bSet), 'Web 4R: Settings button visible & steady');
  if (bSet) {
    await page.mouse.click(bSet.x, bSet.y);
    await waitState(page, (s) => s.experience_4q?.screen === 'settings', 10000);
    const prevMode = (await page.evaluate(() => window.__starlit?.guardians_4r?.raid_mode)) || 'standard';
    const bRm = await steadyMenuBtn(page, 'Menu_set_raid_mode');
    check(Boolean(bRm), 'Web 4R: Base Raid Frequency selector button visible');
    if (bRm) {
      await page.mouse.click(bRm.x, bRm.y);
      const srm = await waitState(page, (s) => s.guardians_4r?.raid_mode && s.guardians_4r.raid_mode !== prevMode, 10000);
      check(Boolean(srm?.guardians_4r?.raid_mode && srm.guardians_4r.raid_mode !== prevMode),
        `Web 4R: Raid Frequency cycled (${prevMode} -> ${srm?.guardians_4r?.raid_mode})`);
      if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4r_settings_raid.png') });
    }
  }

  // Close menu with [Esc] & verify state-synchronized WASD movement
  // 4Y layered Esc: a sub-screen (Settings, Guardians...) closes first, the menu itself last -> press until closed.
  for (let i = 0; i < 4; i++) {
    await page.keyboard.press('Escape');
    const st = await waitState(page, (s) => s.experience_4q?.menu_open === false, 2500);
    if (st?.experience_4q?.menu_open === false) break;
  }
  const sc = await waitState(page, (s) => s.experience_4q?.menu_open === false, 10000);
  check(sc?.experience_4q?.menu_open === false, 'Web 4R: [Esc] closes Main Menu and resumes gameplay');

  const p0 = sc.pos;
  await page.keyboard.down('KeyD');
  const smove = await waitState(page, (s) => Array.isArray(s.pos) && Math.hypot(s.pos[0] - p0[0], s.pos[2] - p0[2]) > 0.25, 15000);
  await page.keyboard.up('KeyD');
  const movedDist = Math.hypot((smove?.pos?.[0] ?? p0[0]) - p0[0], (smove?.pos?.[2] ?? p0[2]) - p0[2]);
  check(movedDist > 0.25, 'Web 4R: WASD movement works smoothly after closing menu', `dist=${movedDist.toFixed(2)}`);

  // Save [K], reload page, verify Raid Mode persisted in SaveV3
  const savedMode = smove?.guardians_4r?.raid_mode || '';
  await page.keyboard.press('KeyK');
  await waitState(page, (s) => String(s.toast || '').toLowerCase().includes('saved'), 10000);
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 60000 });
  const sr = await waitState(page, (s) => Array.isArray(s.pos) && s.guardians_4r, 60000);
  check(sr?.guardians_4r?.raid_mode === savedMode,
    'Web 4R: SaveV3 persists Phase 4R Raid Frequency Mode across full page reload',
    `expected=${savedMode} got=${sr?.guardians_4r?.raid_mode}`);

  // F3 diagnostics screenshot
  await page.keyboard.press('F3');
  await page.waitForTimeout(450);
  if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4r_f3.png') });
  check(errs.length === 0, 'Web 4R: zero browser console/page errors', errs.join(' | '));

  await browser.close();
  console.log(`\nWEB 4R SUMMARY: PASSED ${passed}  FAILED ${failed}`);
  process.exit(failed > 0 ? 1 : 0);
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
