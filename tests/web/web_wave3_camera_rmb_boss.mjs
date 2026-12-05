import { walkStep } from './wasd_step.mjs';
// Wave 3 Real-Canvas-Mouse Web QA:
//   1. Verifies active 3/4 oblique camera (pitch=-36, yaw=-18, ortho=10.8)
//   2. Verifies WASD & Arrow keys move Explorer on foot
//   3. Real RMB clicks walk Explorer from River Glade East Bank -> Water (SWIM) -> West Bank (WALK) -> East Bank
//   4. Real RMB click on Boss Vespara locks target -> move cursor away -> real LMB shoots locked boss -> HP drops!
//   5. Optionally records Playwright video/frames when RECORD_CLIPS=1 for owner proof clips.
import { createRequire } from 'node:module';
import { existsSync, mkdirSync } from 'node:fs';
const { chromium } = createRequire(import.meta.url)('playwright');

const url = process.argv[2] ?? 'http://127.0.0.1:8780/index.html?noenemy';
const outDir = process.argv[3] ?? '.';
const recordClips = process.env.RECORD_CLIPS === '1';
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

  let swimFrame = 0;
  let bossFrame = 0;
  const snapSwim = async () => {
    if (recordClips) await page.screenshot({ path: `${outDir}/clip_swim_${String(swimFrame++).padStart(2, '0')}.png` });
  };
  const snapBoss = async () => {
    if (recordClips) await page.screenshot({ path: `${outDir}/clip_boss_${String(bossFrame++).padStart(2, '0')}.png` });
  };

  await page.goto(url);
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.camera, null, { timeout: 180000 });
  const boot = await page.evaluate(() => window.__starlit);
  check(boot.camera.pitch_deg === -36 && boot.camera.yaw_deg === -18 && Math.abs(boot.camera.ortho_size - 10.8) < 0.05,
    'Active Web camera is 3/4 oblique orthographic', JSON.stringify(boot.camera));

  await page.mouse.click(640, 360);
  await page.waitForTimeout(300);
  await page.keyboard.press('KeyK');
  await page.waitForFunction((k) => !!localStorage.getItem(k), SAVE_KEY, { timeout: 20000 });

  // Verify WASD & Arrow keys move Explorer on foot!
  const pBeforeWasd = (await page.evaluate(() => window.__starlit.pos));
  await page.keyboard.down('KeyD');
  await page.keyboard.down('ArrowRight');
  await page.waitForTimeout(900);
  await page.keyboard.up('KeyD');
  await page.keyboard.up('ArrowRight');
  const pAfterWasd = (await page.evaluate(() => window.__starlit.pos));
  const wasdMove = Math.hypot(pAfterWasd[0] - pBeforeWasd[0], pAfterWasd[2] - pBeforeWasd[2]);
  check(wasdMove > 0.15, 'WASD & Arrow keys move Explorer on foot', `moved=${wasdMove.toFixed(3)}m`);



  // 1. Real RMB Walk -> Swim -> Climb Bank at River Glade!
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [-8.4, 0.0, 8.6];
    obj.location = 'planet';
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && window.__starlit.pos[0] < -6.0, null, { timeout: 180000 });
  await page.waitForTimeout(700);
  await page.mouse.click(640, 360);
  await page.waitForTimeout(250);
  await snapSwim();

  let sawSwim = false;
  // Wall-clock budgets: slow CI runners run SwiftShader game time well below real time (45 s -> 90 s).
  const swimEnd = Date.now() + 90000;
  while (Date.now() < swimEnd) {
    const s = await page.evaluate(() => window.__starlit);
    await snapSwim();
    if (s.route?.traverse === 'swim') {
      sawSwim = true;
      break;
    }
    await walkStep(page, -12.2 - s.pos[0], 8.6 - s.pos[2]);
    await page.waitForTimeout(180);
  }
  const westEnd = Date.now() + 90000;
  while (Date.now() < westEnd) {
    const s = await page.evaluate(() => window.__starlit);
    await snapSwim();
    if (s.route?.traverse === 'walk' && s.pos[0] < -14.0) break;
    await walkStep(page, -15.0 - s.pos[0], 7.8 - s.pos[2]);
    await page.waitForTimeout(180);
  }
  const sWest = await page.evaluate(() => window.__starlit);
  await snapSwim();
  check(sawSwim && sWest.route?.traverse === 'walk' && sWest.pos[0] < -13.8,
    'WASD: East Bank -> SWIM -> West Bank climb-out',
    `sawSwim=${sawSwim} end=${JSON.stringify(sWest.pos)} trav=${sWest.route?.traverse}`);

  // 2. Real RMB Boss Lock-On (Vespara) -> Move Cursor Away -> Real LMB Shoot -> Boss HP drops!
  await page.evaluate((k) => {
    const obj = JSON.parse(localStorage.getItem(k));
    obj.checkpoint_position = [-13.2, 0.0, -7.2];
    obj.location = 'planet';
    localStorage.setItem(k, JSON.stringify(obj));
  }, SAVE_KEY);
  await page.reload();
  await page.waitForFunction(() => !!window.__starlit && !!window.__starlit.boss_rt?.vespara, null, { timeout: 180000 });
  await page.waitForTimeout(800);
  await snapBoss();
  const b0 = await page.evaluate(() => window.__starlit);
  const hpBefore = b0.boss_rt.vespara.hp;
  // Single RMB on Vespara -> locks target! (retry once if SwiftShader was mid-frame)
  for (let attempt = 0; attempt < 3; attempt++) {
    const cur = await page.evaluate(() => window.__starlit);
    if (cur.locked_target === 'Guardian_Vespara') break;
    const [bx, by] = cur.boss_rt.vespara.screen;
    await page.mouse.click(bx, by, { button: 'right' });
    try {
      await page.waitForFunction(() => window.__starlit?.locked_target === 'Guardian_Vespara', null, { timeout: 3500 });
      break;
    } catch {}
  }
  await snapBoss();
  const bLocked = await page.evaluate(() => window.__starlit);
  // Move cursor far away from boss to open bottom-right area, then LMB shoot!
  await page.mouse.move(960, 560);
  await page.waitForTimeout(350);
  await snapBoss();
  await page.mouse.down({ button: 'left' });
  try {
    await page.waitForFunction((hp0) => (window.__starlit?.boss_rt?.vespara?.hp ?? hp0) < hp0, hpBefore, { timeout: 8000 });
  } catch {}
  await snapBoss();
  await page.mouse.up({ button: 'left' });
  await page.waitForTimeout(400);
  await snapBoss();
  const bShot = await page.evaluate(() => window.__starlit);
  await page.screenshot({ path: `${outDir}/wave3_boss_lock_shoot.png` });
  check(bLocked.locked_target === 'Guardian_Vespara' && bShot.boss_rt.vespara.hp < hpBefore,
    'Real RMB locks Vespara, cursor moved away, LMB shoots locked boss & drops HP',
    `locked=${bLocked.locked_target} hp=${hpBefore}->${bShot.boss_rt.vespara.hp}`);

  check(errors.length === 0, 'zero console/page errors', errors.slice(0, 3).join(' | '));
  await context.close();
} finally {
  await browser.close();
}

console.log(`WEB WAVE 3 CAMERA / RMB / BOSS FAILED ${failed} of 5`);
process.exit(failed ? 1 : 0);
