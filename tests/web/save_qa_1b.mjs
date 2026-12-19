// Run against a local release export. Each run owns a fresh browser profile.
import { createRequire } from 'node:module';
import assert from 'node:assert/strict';
import { walkStep } from './wasd_step.mjs';
import { createGuard } from './qa_guard.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const url = process.argv[2] ?? 'http://localhost:8000/index.html?noenemy';
const key = 'STARLiT/user://starlit_1b_save.json';
let pagesForDiag = [];
const guard = createGuard({ name: 'SAVE QA', pages: () => pagesForDiag });
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM_EXECUTABLE_PATH,
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
try {
  await guard.run(async () => {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 0.375 });
  // Wall clock: on a slow CI runner a second game tab (opened while the first runs) took 130 s to load.
  context.setDefaultTimeout(240000);
  const state = page => page.evaluate(() => window.__starlit);
  const boot = async page => {
    await page.waitForFunction(() => !!window.__starlit);
    await page.evaluate(() => document.querySelector('canvas').focus());
  };
  const toast = (page, msg) => page.waitForFunction(msg => window.__starlit.toast.includes(msg), msg);
  const read = (page, suffix = '') => page.evaluate(k => localStorage.getItem(k), key + suffix);
  const press = async (page, code, message) => {
    await page.bringToFront();
    await page.evaluate(() => document.querySelector('canvas')?.focus());
    for (let attempt = 0; attempt < 6; attempt++) {
      await page.keyboard.press(code);
      try {
        await page.waitForFunction(msg => window.__starlit && window.__starlit.toast.includes(msg), message, { timeout: 15000 });
        return;
      } catch {
        await page.evaluate(() => document.querySelector('canvas')?.focus());
      }
    }
    await toast(page, message);
  };
  const open = async () => {
    const page = await context.newPage();
    await page.goto(url);
    await boot(page);
    return page;
  };
  guard.step('open tab A');
  const a = await open();
  pagesForDiag = [a];
  await press(a, 'KeyK', 'Game saved');
  guard.step('open tab B and load the save');
  const b = await open();
  pagesForDiag = [a, b];
  await toast(b, 'Save loaded');
  guard.step('walk tab B to the Lumen pad');
  // Move into range with WASD before A commits so the role change in B attempts an autosave.
  for (let i = 0; i < 25; i++) {
    const p = (await state(b)).pos;
    if (Math.hypot(p[0] - 2.1, p[2] - 15.6) < 0.55) break;
    await walkStep(b, 2.1 - p[0], 15.6 - p[2]);
  }
  await guard.wait(b, () => Math.hypot(window.__starlit.pos[0] - 2.1, window.__starlit.pos[2] - 15.6) < 0.85 && window.__starlit.anim === 'idle',
    { label: 'tab B reaches the Lumen pad and idles', timeout: 240000 });
  const pad = (await state(b)).points_screen.pet_pad;
  await b.mouse.move(...pad);
  await guard.wait(b, () => window.__starlit.prompt.includes('Set Lumen'), { label: 'Lumen pad prompt shows in tab B', timeout: 240000 });
  await a.bringToFront();
  await a.keyboard.press('KeyF');
  await guard.wait(a, () => window.__starlit.flashlight.on, { label: 'flashlight turns on in tab A', timeout: 240000 });
  await press(a, 'KeyK', 'Game saved');
  const latest = await read(a);
  assert.equal(JSON.parse(latest).player.flashlight_on, true);
  await press(b, 'KeyE', 'another tab');
  assert.equal((await state(b)).pet, 'following');
  assert.equal(await read(b), latest);
  console.log('ok   stale role autosave retains primary');
  await press(b, 'KeyK', 'another tab');
  assert.equal(await read(b), latest);
  await press(b, 'KeyL', 'Save loaded');
  assert.equal((await state(b)).flashlight.on, true);
  await press(a, 'KeyK', 'Game saved');
  await press(b, 'KeyK', 'another tab');
  await press(b, 'F8', 'Game saved');
  console.log('ok   stale K preserves primary, L loads it, F8 explicitly overwrites');
  await b.close();
  await a.reload();
  await boot(a);
  const denyPrimary = page => page.evaluate(key => {
    const write = Storage.prototype.setItem;
    Storage.prototype.setItem = function(k, v) {
      if (k === key) throw new DOMException('full', 'QuotaExceededError');
      return write.call(this, k, v);
    };
  }, key);
  const good = await read(a);
  await denyPrimary(a);
  await press(a, 'F9', 'Save failed');
  assert.equal(await read(a), good);
  console.log('ok   F9 with a valid save and denied primary write');
  const snapshot = JSON.parse(good);
  const invalid = ['{', ...[{ hp: {} }, { flashlight_on: 'true' }].map(field =>
    JSON.stringify({ ...snapshot, player: { ...snapshot.player, ...field } }))];
  for (const bad of invalid) {
    await a.reload();
    await boot(a);
    await a.evaluate(([k,v]) => localStorage.setItem(k,v), [key,bad]);
    await a.reload();
    await boot(a);
    assert.equal((await state(a)).save_locked, true);
    await denyPrimary(a);
    await press(a,'F9','Save failed');
    assert.equal(await read(a), bad);
    assert.equal(await read(a,'.rejected'), bad);
    await a.reload();
    await boot(a);
    await press(a,'F9','New game');
    assert.equal(await read(a,'.rejected'),bad);
    // Phase 2A writes SaveV2 (SaveV1 files still load and migrate).
    assert.equal(JSON.parse(await read(a)).save_version,3);
  }
  console.log('ok   invalid JSON, hp and flashlight_on, rejected F9 and successful retry');
  });
} finally {
  await guard.finish(browser);
}
