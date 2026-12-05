// Phase 4J Web Playthrough QA:
// Verifies live Web canvas Phase 4J systems with real keyboard/mouse inputs:
//   1. Starter tools & world HarvestNodes loaded on Verdant Moon
//   2. Real WASD walk + [E] cutting starter Alien Wood tree -> Bag gains alien_wood + Codex discovers it
//   3. Real [I] Inventory, [O] Crafting Workbench, [J] Resource Codex open/close & block shots
//   4. Save ([K]) -> Page Reload -> Tools, Alien Wood & Resource Codex persist cleanly
//   5. Zero console/page errors!
import { createRequire } from 'node:module';
import { existsSync, mkdirSync } from 'node:fs';
import { walkStep } from './wasd_step.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8780/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
mkdirSync(outDir, { recursive: true });
const SAVE_KEY = 'STARLiT/user://starlit_1b_save.json';
const errors = [];
let failed = 0;
const check = (ok, name, detail = '') => {
  if (!ok) failed++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};

const findBrowser = () => [
  process.env.CHROMIUM_EXECUTABLE_PATH,
  'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
  'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
].filter(Boolean).find((p) => existsSync(p));

const browser = await chromium.launch({
  ...(findBrowser() ? { executablePath: findBrowser() } : {}),
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});

try {
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
  const page = await context.newPage();
  // SwiftShader renders ~1-2 fps; a screenshot waits for a frame, which can take
  // longer than Playwright's 30 s action default on a slow CI runner.
  page.setDefaultTimeout(120000);
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(String(e)));

  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.harvest_rt, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);

  const s0 = await page.evaluate(() => window.__starlit);
  check(
    (s0.harvest_rt?.world_node_count ?? 0) >= 20 &&
    Array.isArray(s0.resources_4j?.owned_tools) &&
    s0.resources_4j.owned_tools.includes('cutting_tool'),
    'Phase 4J starter tools & biome HarvestNodes booted on Web',
    `nodes=${s0.harvest_rt?.world_node_count} tools=${JSON.stringify(s0.resources_4j?.owned_tools)}`
  );

  // Save initial state then position right near starter Alien Tree (-7.2, 0, -1.8) to harvest via real [E]
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 20000 });
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [-5.9, 0.0, -1.8];
    obj.location = 'planet';
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] < -4.5, null, { timeout: 180000 });
  await page.mouse.click(640, 360);
  await page.waitForTimeout(400);

  // Walk slightly closer if needed and press [E] to cut Alien Tree
  const nearTree = await page.evaluate(() => window.__starlit);
  if (Math.hypot(nearTree.pos[0] - (-7.2), nearTree.pos[2] - (-1.8)) > 2.1) {
    await walkStep(page, -6.1 - nearTree.pos[0], -1.8 - nearTree.pos[2]);
  }
  await page.keyboard.press('KeyE');
  try {
    await page.waitForFunction(
      () => (window.__starlit?.bag ?? []).some((st) => st.item_id === 'alien_wood' && st.count >= 1),
      null,
      { timeout: 15000 }
    );
  } catch {}
  const afterCut = await page.evaluate(() => window.__starlit);
  const woodCnt = (afterCut.bag ?? []).find((st) => st.item_id === 'alien_wood')?.count ?? 0;
  const codexHasWood = (afterCut.resources_4j?.codex_discovered ?? []).includes('alien_wood');
  check(woodCnt >= 1 && codexHasWood,
    'Real [E] harvest cuts Alien Tree -> +1 Alien Wood & unlocks Resource Codex',
    `wood=${woodCnt} codex=${codexHasWood}`);

  // Test [I] Inventory, [O] Crafting Workbench, [J] Resource Codex modals + Esc close
  await page.keyboard.press('KeyI');
  await page.waitForFunction(() => window.__starlit?.phase4j_ui?.tab === 'inventory', null, { timeout: 8000 });
  const uiInv = await page.evaluate(() => window.__starlit.phase4j_ui);
  await page.keyboard.press('KeyO');
  await page.waitForFunction(() => window.__starlit?.phase4j_ui?.tab === 'crafting', null, { timeout: 8000 });
  const uiCraft = await page.evaluate(() => window.__starlit.phase4j_ui);
  await page.keyboard.press('KeyJ');
  await page.waitForFunction(() => window.__starlit?.phase4j_ui?.tab === 'codex', null, { timeout: 8000 });
  const uiCodex = await page.evaluate(() => window.__starlit.phase4j_ui);
  await page.keyboard.press('Escape');
  await page.waitForFunction(() => window.__starlit?.phase4j_ui?.open === false, null, { timeout: 8000 });
  const uiClosed = await page.evaluate(() => window.__starlit.phase4j_ui);
  check(uiInv.open && uiCraft.open && uiCodex.open && !uiClosed.open,
    'Inventory [I], Crafting [O], and Resource Codex [J] open & close via keyboard',
    `tabs=${uiInv.tab}/${uiCraft.tab}/${uiCodex.tab} closed=${!uiClosed.open}`);

  // Save [K] -> Reload -> Verify Alien Wood & Codex persist across browser reload!
  await page.keyboard.press('KeyK');
  await page.waitForTimeout(700);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.resources_4j, null, { timeout: 180000 });
  const reloaded = await page.evaluate(() => window.__starlit);
  const woodReload = (reloaded.bag ?? []).find((st) => st.item_id === 'alien_wood')?.count ?? 0;
  const codexReload = (reloaded.resources_4j?.codex_discovered ?? []).includes('alien_wood');
  await page.screenshot({ path: `${outDir}/web_4j_verified.png` });
  check(woodReload >= 1 && codexReload,
    'Save -> Reload preserves Phase 4J resources & Codex discovery on Web',
    `wood=${woodReload} codex=${codexReload}`);

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB PHASE 4J QA FAILED ${failed} of 5`);
process.exit(failed ? 1 : 0);
