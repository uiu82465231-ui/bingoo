// Phase 4I Web Real-UI Verification (Seeded Frontier + Cross-Seam Outpost + K Save + Reload):
//   node tests/web/web_playthrough_4i.mjs "http://127.0.0.1:8778/index.html?noenemy" out_dir
// Mode: Starts from SaveV3 fixture positioned at Crescent Ridge / Frontier Gate (34.5, 0, 5.0)
//       with planet-1 materials in Bag/Locker, then uses REAL keyboard & mouse input:
//       KeyD walks through Frontier Gate -> assigns seed 40291 -> streams Frontier chunks ->
//       KeyB opens Build Mode -> KeyZ rotates 45° -> LMB places Field Storage in Frontier ->
//       KeyK saves -> browser reload restores exact Frontier seed, Explorer pos & Field Storage!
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
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.frontier, null, { timeout: 180000 });
  const boot = await page.evaluate(() => window.__starlit);
  check(boot.frontier.world_seed === 0 && boot.frontier.generator_version === 1,
    'Web build publishes Phase 4I frontier state (world_seed=0, version=1)');

  // Focus canvas, save baseline SaveV3, seed position right west of Frontier Gate (34.5, 0, 5.0) + materials
  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await page.waitForFunction(() => !!localStorage.getItem('STARLiT/user://starlit_1b_save.json'), null, { timeout: 15000 });
  await page.evaluate(() => {
    const key = 'STARLiT/user://starlit_1b_save.json';
    const obj = JSON.parse(localStorage.getItem(key));
    obj.checkpoint_position = [34.5, 0.0, 5.0];
    obj.location = 'planet';
    obj.bag = [{ item_id: 'ore_cyan', count: 2 }, { item_id: 'ore_violet', count: 1 }];
    obj.locker = [{ item_id: 'ore_cyan', count: 4 }, { item_id: 'ore_violet', count: 2 }];
    localStorage.setItem(key, JSON.stringify(obj));
  });
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] > 18, null, { timeout: 180000 });

  // Focus canvas and walk east across Frontier Gate (x=36.0, z=5.0) using REAL RMB canvas clicks!
  const rmbStep = async (dx, dz) => {
    const s = await page.evaluate(() => window.__starlit);
    const ppm = 720 / (s.camera?.ortho_size ?? 10.8);
    const yaw = ((s.camera?.yaw_deg ?? -18) * Math.PI) / 180;
    const pitch = (Math.abs(s.camera?.pitch_deg ?? -36) * Math.PI) / 180;
    const sx = Math.max(80, Math.min(1200, s.screen[0] + (dx * Math.cos(yaw) - dz * Math.sin(yaw)) * ppm));
    const sy = Math.max(80, Math.min(640, s.screen[1] + (dx * Math.sin(yaw) + dz * Math.cos(yaw)) * Math.sin(pitch) * ppm + 30));
    await page.mouse.click(sx, sy, { button: 'right' });
  };
  await page.mouse.click(640, 360);
  await page.waitForTimeout(250);
  const walkEnd = Date.now() + 30000;
  while (Date.now() < walkEnd) {
    const pos = await page.evaluate(() => window.__starlit?.pos ?? [0, 0, 5]);
    if (pos[0] >= 37.5) break;
    await rmbStep(Math.min(4.0, 39.0 - pos[0]), 5.0 - pos[2]);
    await page.waitForTimeout(750);
  }
  await page.waitForTimeout(600);

  const inFrontier = await page.evaluate(() => window.__starlit);
  check(inFrontier.pos[0] >= 36.0 && inFrontier.frontier.world_seed === 40291 && inFrontier.frontier_rt.active_count > 0,
    'Real RMB clicks cross Frontier Gate -> assigns seed 40291 & streams Frontier chunks',
    `pos=${JSON.stringify(inFrontier.pos)} seed=${inFrontier.frontier.world_seed} chunks=${inFrontier.frontier_rt.active_count}`);

  // Press KeyB -> KeyZ -> LMB click to place Field Storage inside Seeded Frontier!
  await page.keyboard.press('KeyB');
  await page.waitForTimeout(600);
  await page.keyboard.press('KeyZ');
  await page.waitForTimeout(450);
  let placed = false;
  for (const [mx, my] of [[760, 420], [720, 460], [680, 480], [800, 400], [640, 460], [580, 440]]) {
    await page.mouse.move(mx, my);
    await page.waitForTimeout(550);
    const ui = await page.evaluate(() => window.__starlit.outpost_ui);
    if (ui.ghost_valid) {
      await page.mouse.click(mx, my);
      await page.waitForTimeout(700);
      placed = true;
      break;
    }
  }
  await page.keyboard.press('KeyB');
  await page.waitForTimeout(400);

  const afterBuild = await page.evaluate(() => window.__starlit);
  check(placed && afterBuild.outpost.structures.length === 1 && afterBuild.outpost.structures[0].position[0] >= 36.0,
    'Real UI placed Field Storage inside Seeded Frontier',
    JSON.stringify(afterBuild.outpost.structures[0] || null));

  // Press KeyK to save & reload browser immediately -> verify Frontier seed, Explorer pos & Field Storage persist!
  const snapBox = afterBuild.outpost.structures[0];
  await page.keyboard.press('KeyK');
  await page.waitForFunction(() => {
    const raw = localStorage.getItem('STARLiT/user://starlit_1b_save.json');
    if (!raw) return false;
    try {
      const o = JSON.parse(raw);
      return o.frontier?.world_seed === 40291 && (o.outpost?.structures?.length ?? 0) === 1;
    } catch { return false; }
  }, null, { timeout: 30000 });
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.frontier?.world_seed === 40291, null, { timeout: 180000 });
  const reloaded = await page.evaluate(() => window.__starlit);
  const rbox = reloaded.outpost.structures[0];
  check(reloaded.pos[0] >= 36.0 && !!rbox && rbox.id === snapBox.id && rbox.rotation_deg === 45,
    'Reload inside Seeded Frontier restores floor, Explorer pos, seed 40291 & Field Storage',
    `pos=${JSON.stringify(reloaded.pos)} box=${JSON.stringify(rbox)}`);

  await page.screenshot({ path: `${outDir}/web_4i_verified.png` });
  check(errors.length === 0, 'no console errors', errors.slice(0, 3).join(' | '));
} finally {
  await browser.close();
}
console.log(`WEB 4I FAILED ${failed} of 6`);
process.exit(failed ? 1 : 0);
