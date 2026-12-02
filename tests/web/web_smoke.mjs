// Optional browser smoke test for the Web export (not part of the Godot suite).
// Drives real keyboard/mouse input in Chromium and reads window.__starlit,
// which the game publishes on Web builds only (scripts/world/greybox_1a.gd).
//
//   godot --headless --path . --export-release "Web" build/web/index.html
//   python3 -m http.server --directory build/web 8000 &
//   node tests/web/web_smoke.mjs http://localhost:8000/index.html out_dir
//
// Needs the `playwright` package and a Chromium build (npm i playwright).
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const url = process.argv[2] ?? 'http://localhost:8000/index.html';
const outDir = process.argv[3] ?? '.';
const results = [];
const check = (ok, name, detail = '') => {
  results.push({ ok, name, detail });
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? ' — ' + detail : ''}`);
};

const browser = await chromium.launch({
  args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
});
const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
const errors = [];
page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', (e) => errors.push(String(e)));

await page.goto(url);
const state = () => page.evaluate(() => window.__starlit ?? null);
await page.waitForFunction(() => window.__starlit !== undefined, null, { timeout: 180000 });
await page.waitForTimeout(1500);
let s = await state();
check(s !== null, 'game boots and publishes state', JSON.stringify(s));
await page.screenshot({ path: `${outDir}/web_01_boot.png` });

// Opening frame: the bug on the upper floor is fully on screen, below the
// HUD toast row (y 56), at the 1280x720 reference size.
const [vw, vh] = s.viewport;
check(vw === 1280 && vh === 720, 'boot viewport is 1280x720', `${vw}x${vh}`);
check(s.enemy_top_screen[1] >= 56 && s.enemy_feet_screen[1] <= vh - 8
  && s.enemy_feet_screen[0] > 0 && s.enemy_feet_screen[0] < vw,
  'whole bug visible at boot', `top y ${s.enemy_top_screen[1].toFixed(0)}, feet y ${s.enemy_feet_screen[1].toFixed(0)}`);
check(s.player_screen[1] > 0 && s.player_screen[1] < vh, 'explorer visible at boot', `y ${s.player_screen[1].toFixed(0)}`);

// Focus the canvas.
await page.mouse.click(640, 200);
await page.waitForTimeout(300);

// WASD: hold W for 1 s -> moves toward -Z (screen up).
s = await state();
const z0 = s.pos[2];
await page.keyboard.down('KeyW');
await page.waitForTimeout(1000);
await page.keyboard.up('KeyW');
await page.waitForTimeout(300);
s = await state();
check(s.pos[2] < z0 - 1.0, 'W moves the explorer up the screen', `z ${z0.toFixed(2)} -> ${s.pos[2].toFixed(2)}`);

// Diagonal W+D.
const p0 = (await state()).pos;
await page.keyboard.down('KeyD');
await page.keyboard.down('KeyS');
await page.waitForTimeout(800);
await page.keyboard.up('KeyD');
await page.keyboard.up('KeyS');
await page.waitForTimeout(300);
const p1 = (await state()).pos;
check(p1[0] > p0[0] + 0.5 && p1[2] > p0[2] + 0.5, 'S+D moves diagonally', `${p0.map(v=>v.toFixed(1))} -> ${p1.map(v=>v.toFixed(1))}`);

// Flashlight toggle.
const f0 = (await state()).flashlight;
await page.keyboard.press('KeyF');
await page.waitForTimeout(400);
check((await state()).flashlight === !f0, 'F toggles flashlight', `${f0} -> ${(await state()).flashlight}`);
await page.keyboard.press('KeyF');
await page.waitForTimeout(300);

// Dash with Shift.
await page.keyboard.down('KeyD');
await page.keyboard.press('Space');
await page.waitForTimeout(120);
const afterDash = await state();
await page.keyboard.up('KeyD');
check(afterDash.dash_ready === false, 'Space starts a dash (cooldown running)');

// Mouse aim on the floor.
await page.mouse.move(400, 500);
await page.waitForTimeout(400);
s = await state();
check(s.aim_kind === 'floor', 'mouse ray aims at real floor', s.aim_kind);

// Open fixture (key 3), pause AI (P), aim at the bug and click to shoot.
await page.keyboard.press('Digit3');
await page.waitForTimeout(400);
await page.keyboard.press('KeyP');
await page.waitForTimeout(400);
s = await state();
check(s.fixture === 'open', 'key 3 selects open fixture', s.fixture);
const hp0 = s.enemy_hp;
await page.mouse.move(s.enemy_screen[0], s.enemy_screen[1]);
await page.waitForTimeout(400);
await page.mouse.down();
await page.waitForTimeout(150);
await page.mouse.up();
await page.waitForTimeout(500);
s = await state();
check(s.enemy_hp < hp0, 'left click shoots and damages the bug', `hp ${hp0} -> ${s.enemy_hp}, shot=${s.shot}`);
await page.screenshot({ path: `${outDir}/web_02_after_shot.png` });

// Reset with R.
await page.keyboard.press('KeyR');
await page.waitForTimeout(500);
s = await state();
check(s.enemy_hp === 5 && s.hp === 5, 'R resets HP', JSON.stringify({ hp: s.hp, enemy: s.enemy_hp }));

check(errors.length === 0, 'no console errors', errors.slice(0, 5).join(' | '));
console.log('fps (software GL):', s.fps);
await browser.close();
const failed = results.filter((r) => !r.ok).length;
console.log(`\nWEB PASSED ${results.length - failed} FAILED ${failed}`);
process.exit(failed ? 1 : 0);
