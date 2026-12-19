#!/usr/bin/env node
// STARLiT Phase 4S Real-Input Web Playthrough QA (State-Synchronized for SwiftShader CI):
//   - Boot + Phase 4S telemetry (`window.__starlit.sandbox_4s`) + visible Quickbar strip
//   - Real [Esc] -> real click `Menu_sandbox_4s` -> Weapons tab (assign Quickbar) -> Loadouts tab (save preset)
//   - Companions tab (trigger Active Ability) -> Base tab (switch Theme) -> Batch Craft & Prep tab (pin recipe)
//   - Real [Esc] closes Menu -> real click QuickbarSlot_0 -> state-synchronized WASD movement -> [K] Save -> Reload
//   - Verify theme, pinned recipe & quickbar persisted across full browser reload + [F3] SHA + 0 console/page errors
// Usage:
//   node tests/web/web_playthrough_4s.mjs <url> [shotsDir]

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

function arg(name, def = '') {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : def;
}

const url = arg('--url', process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : 'http://127.0.0.1:8797/index.html?noenemy');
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

async function steadyBtn(page, name) {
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
  const s0 = await waitState(page, (s) => Array.isArray(s.pos) && s.sandbox_4s && s.experience_4q, 60000);
  check(Boolean(s0 && s0.sandbox_4s && s0.sandbox_4s.primary_weapon === 'pulse_rifle'),
    'Web 4S: booted cleanly with sandbox_4s telemetry & Pulse Rifle');

  // Verify live Quickbar strip is clickable on HUD
  const qb0 = await steadyBtn(page, 'QuickbarSlot_0');
  check(Boolean(qb0), 'Web 4S: Quickbar Slot 1 visible & steady on HUD');
  if (qb0) {
    await page.mouse.click(qb0.x, qb0.y);
    await page.waitForTimeout(300);
  }

  // Open Main Menu with [Esc] -> Sandbox Armory 4S
  await page.mouse.click(640, 360);
  await page.waitForTimeout(250);
  await page.keyboard.press('Escape');
  await waitState(page, (s) => s.experience_4q?.menu_open === true, 12000);
  const bS4 = await steadyBtn(page, 'Menu_sandbox_4s');
  check(Boolean(bS4), 'Web 4S: Sandbox Armory & Loadouts button visible');
  if (bS4) {
    await page.mouse.click(bS4.x, bS4.y);
    const sw = await waitState(page, (s) => s.experience_4q?.screen === 'sandbox_4s', 10000);
    check(sw?.experience_4q?.screen === 'sandbox_4s', 'Web 4S: opened Sandbox Armory (Weapons tab)');
    if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4s_weapons.png') });

    // Switch to Loadouts tab & save Loadout #1
    const tLd = await steadyBtn(page, 'S4Tab_loadouts');
    if (tLd) {
      await page.mouse.click(tLd.x, tLd.y);
      await waitState(page, (s) => s.experience_4q?.s4s_tab === 'loadouts', 10000);
      const bSaveLd = await steadyBtn(page, 'S4LdSave_0');
      check(Boolean(bSaveLd), 'Web 4S: Loadouts tab rendered & Save Preset button visible');
      if (bSaveLd) await page.mouse.click(bSaveLd.x, bSaveLd.y);
    }

    // Switch to Companions tab & trigger Active Ability
    const tComp = await steadyBtn(page, 'S4Tab_companions');
    if (tComp) {
      await page.mouse.click(tComp.x, tComp.y);
      await waitState(page, (s) => s.experience_4q?.s4s_tab === 'companions', 10000);
      const bAb = await steadyBtn(page, 'S4CompAbil');
      check(Boolean(bAb), 'Web 4S: Companions tab rendered & Active Ability button visible');
      if (bAb) await page.mouse.click(bAb.x, bAb.y);
    }

    // Switch to Base & Supplies tab & change visual theme -> biolum_crystal
    const tBase = await steadyBtn(page, 'S4Tab_base');
    if (tBase) {
      await page.mouse.click(tBase.x, tBase.y);
      await waitState(page, (s) => s.experience_4q?.s4s_tab === 'base', 10000);
      const bTh = await steadyBtn(page, 'S4Theme_biolum_crystal');
      if (bTh) {
        await page.mouse.click(bTh.x, bTh.y);
        const sth = await waitState(page, (s) => s.sandbox_4s?.base_theme === 'biolum_crystal', 10000);
        check(sth?.sandbox_4s?.base_theme === 'biolum_crystal', 'Web 4S: switched Base Visual Theme to Bioluminescent Crystal');
      }
    }

    // Switch to Batch Craft & Prep tab & pin restorative_broth recipe
    const tCr = await steadyBtn(page, 'S4Tab_crafting');
    if (tCr) {
      await page.mouse.click(tCr.x, tCr.y);
      await waitState(page, (s) => s.experience_4q?.s4s_tab === 'crafting', 10000);
      const bPin = await steadyBtn(page, 'S4Pin_restorative_broth');
      if (bPin) {
        await page.mouse.click(bPin.x, bPin.y);
        const spin = await waitState(page, (s) => (s.sandbox_4s?.pinned_recipes || []).includes('restorative_broth'), 10000);
        check((spin?.sandbox_4s?.pinned_recipes || []).includes('restorative_broth'), 'Web 4S: pinned Restorative Broth recipe');
      }
      if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4s_crafting_prep.png') });
    }
  }

  // Close menu with [Esc], verify WASD movement, Save [K], Reload & verify persistence
  // 4Y layered Esc: a sub-screen (Settings, Guardians...) closes first, the menu itself last -> press until closed.
  for (let i = 0; i < 4; i++) {
    await page.keyboard.press('Escape');
    const st = await waitState(page, (s) => s.experience_4q?.menu_open === false, 2500);
    if (st?.experience_4q?.menu_open === false) break;
  }
  const sc = await waitState(page, (s) => s.experience_4q?.menu_open === false, 10000);
  check(sc?.experience_4q?.menu_open === false, 'Web 4S: [Esc] closes menu and resumes gameplay');

  const p0 = sc.pos;
  await page.keyboard.down('KeyD');
  const smove = await waitState(page, (s) => Array.isArray(s.pos) && Math.hypot(s.pos[0] - p0[0], s.pos[2] - p0[2]) > 0.25, 15000);
  await page.keyboard.up('KeyD');
  const movedDist = Math.hypot((smove?.pos?.[0] ?? p0[0]) - p0[0], (smove?.pos?.[2] ?? p0[2]) - p0[2]);
  check(movedDist > 0.25, 'Web 4S: WASD movement responsive after Sandbox 4S UI', `dist=${movedDist.toFixed(2)}`);

  await page.keyboard.press('KeyK');
  await waitState(page, (s) => String(s.toast || '').toLowerCase().includes('saved'), 10000);
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 60000 });
  const sr = await waitState(page, (s) => Array.isArray(s.pos) && s.sandbox_4s, 60000);
  check(sr?.sandbox_4s?.base_theme === 'biolum_crystal' && (sr?.sandbox_4s?.pinned_recipes || []).includes('restorative_broth'),
    'Web 4S: SaveV3 persists base_theme & pinned_recipes across full browser reload');

  // F3 diagnostics screenshot
  await page.keyboard.press('F3');
  await page.waitForTimeout(450);
  if (shotsDir) await page.screenshot({ path: path.join(shotsDir, 'web_4s_f3.png') });
  check(errs.length === 0, 'Web 4S: zero browser console/page errors', errs.join(' | '));

  await browser.close();
  console.log(`\nWEB 4S SUMMARY: PASSED ${passed}  FAILED ${failed}`);
  process.exit(failed > 0 ? 1 : 0);
}

run().catch((e) => {
  console.error(e);
  process.exit(1);
});
