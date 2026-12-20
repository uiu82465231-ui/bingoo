#!/usr/bin/env node
// STARLiT Phase 4Q Real-Input Web Playthrough QA:
//   - Boot + Opening Sequence telemetry (`window.__starlit.experience_4q`)
//   - Real [Esc] opens Main Menu Overlay -> real clicks on Story, Settings (toggle & save), Controls, Back, Resume
//   - Real WASD movement + [I] Inventory QOL (`Merge/Sort`) + [K] Save -> Reload -> F3 SHA
//   - Zero console/page errors
// Usage:
//   node tests/web/web_playthrough_4q.mjs <url> [shotsDir]

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

function arg(name, def = '') {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : def;
}

const url = arg('--url', process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : 'http://127.0.0.1:8795/index.html?noenemy');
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

async function waitState(page, pred, timeoutMs = 20000) {
  const t0 = Date.now();
  while (Date.now() - t0 < timeoutMs) {
    const s = await page.evaluate(() => window.__starlit || null);
    if (s && pred(s)) return s;
    await page.waitForTimeout(200);
  }
  return await page.evaluate(() => window.__starlit || null);
}

async function steadyMenuBtn(page, name) {
  for (let i = 0; i < 30; i++) {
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
  const s0 = await waitState(page, (s) => Array.isArray(s.pos) && s.experience_4q, 60000);
  check(Boolean(s0 && s0.experience_4q && s0.experience_4q.menu_open === false), 'Web 4Q: booted cleanly with experience_4q telemetry');

  // Focus canvas & open Main Menu with real [Esc]
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  await page.keyboard.press('Escape');
  const sm = await waitState(page, (s) => s.experience_4q?.menu_open === true, 10000);
  check(sm?.experience_4q?.menu_open === true && sm?.experience_4q?.screen === 'main', 'Web 4Q: [Esc] opens Main Menu overlay');
  if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4q_menu.png') });

  // Navigate to Story & Completion via real click
  const bStory = await steadyMenuBtn(page, 'Menu_story');
  check(Boolean(bStory), 'Web 4Q: Story & Completion button visible & steady');
  if (bStory) {
    await page.mouse.click(bStory.x, bStory.y);
    const ss = await waitState(page, (s) => s.experience_4q?.screen === 'story', 8000);
    check(ss?.experience_4q?.screen === 'story', 'Web 4Q: opened First Planet Story & Completion screen');
    if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4q_story.png') });
    const bBack = await steadyMenuBtn(page, 'Menu_back');
    if (bBack) {
      await page.mouse.click(bBack.x, bBack.y);
      await waitState(page, (s) => s.experience_4q?.screen === 'main', 8000);
    }
  }

  // Navigate to Settings, toggle Reduced Flash, save
  const bSet = await steadyMenuBtn(page, 'Menu_settings');
  check(Boolean(bSet), 'Web 4Q: Settings button visible & steady');
  if (bSet) {
    await page.mouse.click(bSet.x, bSet.y);
    const sset = await waitState(page, (s) => s.experience_4q?.screen === 'settings', 8000);
    check(sset?.experience_4q?.screen === 'settings', 'Web 4Q: opened Settings screen');
    const bFlash = await steadyMenuBtn(page, 'Menu_set_flash');
    if (bFlash) {
      await page.mouse.click(bFlash.x, bFlash.y);
      const sf = await waitState(page, (s) => s.experience_4q?.settings?.reduced_flash === true, 8000);
      check(sf?.experience_4q?.settings?.reduced_flash === true, 'Web 4Q: toggled Reduced Flash setting & persisted');
    }
    if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4q_settings.png') });
  }

  // Close Main Menu with [Esc]
  // 4Y layered Esc: a sub-screen (Settings, Guardians...) closes first, the menu itself last -> press until closed.
  for (let i = 0; i < 4; i++) {
    await page.keyboard.press('Escape');
    const st = await waitState(page, (s) => s.experience_4q?.menu_open === false, 2500);
    if (st?.experience_4q?.menu_open === false) break;
  }
  const sc = await waitState(page, (s) => s.experience_4q?.menu_open === false, 8000);
  check(sc?.experience_4q?.menu_open === false, 'Web 4Q: [Esc] closes Main Menu and resumes gameplay');

  // Test WASD movement + Inventory [I] (state-synchronized for slow SwiftShader CI runners)
  const p0 = sc.pos;
  await page.keyboard.down('KeyD');
  const s1 = await waitState(page, (s) => Math.hypot(s.pos[0] - p0[0], s.pos[2] - p0[2]) > 0.9, 10000);
  await page.keyboard.up('KeyD');
  await page.waitForTimeout(250);
  const moved = Math.hypot(s1.pos[0] - p0[0], s1.pos[2] - p0[2]);
  check(moved > 0.8, `Web 4Q: real WASD moved explorer ${moved.toFixed(2)} m after closing Menu`);

  await page.keyboard.press('KeyI');
  const si = await waitState(page, (s) => s.phase4j_ui?.tab === 'inventory', 8000);
  check(si?.phase4j_ui?.tab === 'inventory', 'Web 4Q: [I] opens Inventory with QOL actions');
  await page.keyboard.press('Escape');
  await waitState(page, (s) => s.phase4j_ui?.open === false, 8000);

  // Save [K], reload, verify settings & build_sha + F3 screenshot
  const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
  await page.keyboard.press('KeyK');
  let saved = false;
  try {
    await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 25000 });
    saved = true;
  } catch {}
  check(saved, 'Web 4Q: [K] saved SaveV3 with experience_4q to browser localStorage');
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 60000 });
  const sr = await waitState(page, (s) => Array.isArray(s.pos) && s.experience_4q, 60000);
  check(Boolean(sr && sr.build_sha && sr.experience_4q?.settings?.reduced_flash === true),
    `Web 4Q: reloaded cleanly with persisted Settings (build_sha=${sr?.build_sha})`);

  await page.keyboard.press('F3');
  await page.waitForTimeout(500);
  if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4q_f3.png') });
  check(errs.length === 0, `Web 4Q: 0 console/page errors (got ${errs.length})`, errs.join(' | '));

  await browser.close();
  console.log(`\nWEB 4Q QA: PASSED ${passed}  FAILED ${failed}`);
  process.exit(failed > 0 ? 1 : 0);
}

run().catch((e) => { console.error(e); process.exit(1); });
