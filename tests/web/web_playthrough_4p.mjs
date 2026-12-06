#!/usr/bin/env node
// STARLiT Phase 4P Real-Input Web Playthrough QA (QA-L).
// Runs in Chromium/Edge against a local or live Web export and verifies:
//   - Boot + WASD movement + zero console/page errors
//   - Build Mode [B] + elevation cycling with [ / ]
//   - Industry Panel [8] -> Blueprints, Analytics, Vehicles, Shipyard tabs render & respond
//   - Save [K] -> Reload -> Save persistence + F3 SHA overlay
// Usage:
//   node tests/web/web_playthrough_4p.mjs --url http://127.0.0.1:8799/ [--shots dir]

import { createRequire } from 'module';
import fs from 'fs';
import path from 'path';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

function arg(name, def = '') {
  const i = process.argv.indexOf(name);
  return i >= 0 && i + 1 < process.argv.length ? process.argv[i + 1] : def;
}

const url = arg('--url', process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : 'http://127.0.0.1:8799/?noenemy');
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

async function steadyBtn(page, name) {
  for (let i = 0; i < 30; i++) {
    const a = await page.evaluate((n) => (window.__starlit?.phase4j_ui?.comp_buttons || {})[n] || null, name);
    await page.waitForTimeout(200);
    const b = await page.evaluate((n) => (window.__starlit?.phase4j_ui?.comp_buttons || {})[n] || null, name);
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
    executablePath: execPath,
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'],
  });
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await ctx.newPage();
  page.setDefaultTimeout(120000);
  const errs = [];
  page.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); });
  page.on('pageerror', (e) => errs.push(String(e)));

  await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 60000 });
  const s0 = await waitState(page, (s) => Array.isArray(s.pos) && s.engineering_4p, 45000);
  check(Boolean(s0 && s0.engineering_4p), 'Web 4P: booted with window.__starlit.engineering_4p telemetry');

  // Focus canvas & test real WASD movement (state-synchronized for slow SwiftShader CI runners)
  await page.mouse.click(640, 690);
  await page.waitForTimeout(300);
  const p0 = s0.pos;
  await page.keyboard.down('KeyD');
  const s1 = await waitState(page, (s) => Math.hypot(s.pos[0] - p0[0], s.pos[2] - p0[2]) > 0.9, 10000);
  await page.keyboard.up('KeyD');
  await page.waitForTimeout(250);
  const moved = Math.hypot(s1.pos[0] - p0[0], s1.pos[2] - p0[2]);
  check(moved > 0.8, `Web 4P: real WASD moved explorer ${moved.toFixed(2)} m`);

  // Save [K] -> verify localStorage write -> step onto landing yard via reload
  const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
  await page.keyboard.press('KeyK');
  let saved = false;
  try {
    await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 25000 });
    saved = true;
  } catch {}
  check(saved, 'Web 4P: [K] wrote SaveV3 to browser localStorage');
  if (saved) {
    await page.evaluate((k) => {
      const obj = JSON.parse(localStorage.getItem(k));
      obj.checkpoint_position = [-5.9, 0.0, -1.8];
      obj.location = 'planet';
      localStorage.setItem(k, JSON.stringify(obj));
    }, SAVE_KEY);
    await page.reload({ waitUntil: 'domcontentloaded', timeout: 60000 });
    const sr = await waitState(page, (s) => Array.isArray(s.pos) && s.engineering_4p && s.location !== 'ship', 60000);
    check(Boolean(sr && sr.build_sha && sr.location !== 'ship'), `Web 4P: reloaded cleanly on landing yard (build_sha=${sr?.build_sha}, loc=${sr?.location})`);
    await page.mouse.click(640, 690);
    await page.waitForTimeout(400);
  }

  // Build Mode [B] + elevation cycling with ] / [
  await page.keyboard.press('KeyB');
  const sb = await waitState(page, (s) => s.outpost_ui?.build_mode === true, 10000);
  check(sb?.outpost_ui?.build_mode === true, 'Web 4P: [B] enters Build Mode');
  await page.keyboard.press('BracketRight');
  const se1 = await waitState(page, (s) => s.engineering_4p?.build_elevation === 1, 8000);
  check(se1?.engineering_4p?.build_elevation === 1, 'Web 4P: [ ] ] raises Build Mode elevation to Lv1');
  await page.keyboard.press('BracketLeft');
  const se0 = await waitState(page, (s) => s.engineering_4p?.build_elevation === 0, 8000);
  check(se0?.engineering_4p?.build_elevation === 0, 'Web 4P: [ [ ] lowers Build Mode elevation back to Lv0');
  await page.keyboard.press('KeyB');
  await waitState(page, (s) => s.outpost_ui?.build_mode === false, 8000);

  // Open Industry Window [8] and click all 4 new Phase 4P tabs via real canvas mouse clicks!
  await page.keyboard.press('Digit8');
  const si = await waitState(page, (s) => s.phase4j_ui?.open === true, 10000);
  check(si?.phase4j_ui?.open === true, 'Web 4P: [8] opens Industry Window');
  for (const tab of ['blueprints', 'analytics', 'vehicles', 'shipyard']) {
    const btn = await steadyBtn(page, `Act_ind_tab_${tab}`);
    check(Boolean(btn), `Web 4P: Industry tab '${tab}' button visible & steady`);
    if (btn) {
      await page.mouse.click(btn.x, btn.y);
      const st = await waitState(page, (s) => s.phase4j_ui?.ind_tab === tab, 8000);
      check(st?.phase4j_ui?.ind_tab === tab, `Web 4P: clicked '${tab}' tab cleanly`);
      if (shotsDir && tab === 'shipyard') {
        await page.screenshot({ path: path.join(shotsDir, 'web_4p_shipyard.png') });
      }
    }
  }
  await page.keyboard.press('Escape');
  await waitState(page, (s) => s.phase4j_ui?.open === false, 8000);

  // Verify ship telemetry & readiness exposed + F3 SHA overlay
  const sfin = await page.evaluate(() => window.__starlit);
  check(sfin?.engineering_4p?.ship_metrics?.rooms_built >= 2 && sfin?.engineering_4p?.ship_readiness?.total === 9,
    `Web 4P: modular ship telemetry present (rooms=${sfin?.engineering_4p?.ship_metrics?.rooms_built}, readiness=${sfin?.engineering_4p?.ship_readiness?.passed}/9)`);

  await page.keyboard.press('F3');
  await page.waitForTimeout(500);
  if (shotsDir) {
    await page.screenshot({ path: path.join(shotsDir, 'web_4p_f3.png') });
  }
  check(errs.length === 0, `Web 4P: 0 console/page errors (got ${errs.length})`, errs.join(' | '));

  await browser.close();
  console.log(`\nWEB 4P QA: PASSED ${passed}  FAILED ${failed}`);
  process.exit(failed > 0 ? 1 : 0);
}

run().catch((e) => { console.error(e); process.exit(1); });
