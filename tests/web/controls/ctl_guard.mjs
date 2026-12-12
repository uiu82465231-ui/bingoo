// 4W-05E E2 control for tests/web/qa_guard.mjs (not a suite). Modes (argv[2]):
//   pass          every wait is satisfied                      -> exit 0, "ok" line
//   stuck-wait    a bounded wait never becomes true            -> exit 1 within ~2 s, labelled step + DIAG line
//   stuck-script  an unbounded await never resolves (watchdog) -> exit 1 within ~2 s, labelled step + DIAG line
//   assert        an assertion throws in the body              -> exit 1, labelled step + DIAG line
import { createRequire } from 'node:module';
import assert from 'node:assert/strict';
import { createGuard } from '../qa_guard.mjs';
const { chromium } = createRequire(import.meta.url)('playwright');
const mode = process.argv[2] ?? 'pass';
const browser = await chromium.launch({ args: ['--no-sandbox'] });
const page = await browser.newPage();
await page.setContent('<html><body>control</body></html>');
await page.evaluate(() => { window.__starlit = { pos: [1, 0, 2], prompt: 'control', toast: '', anim: 'idle', fps: 1, location: 'planet' }; setTimeout(() => { window.__ready = true; }, 100); });
const guard = createGuard({ name: 'CONTROL', budgetMs: 2000, pages: () => [page] });
try {
  await guard.run(async () => {
    guard.step('control: wait for ready flag');
    if (mode === 'pass') {
      await guard.wait(page, () => window.__ready === true, { label: 'ready flag', timeout: 5000 });
      console.log('ok   control pass');
    } else if (mode === 'stuck-wait') {
      await guard.wait(page, () => window.__never === true, { label: 'a flag that never comes', timeout: 1000 });
    } else if (mode === 'stuck-script') {
      guard.step('control: unbounded await');
      await new Promise(() => {});
    } else if (mode === 'assert') {
      guard.step('control: assertion');
      assert.equal(1, 2);
    }
  });
} finally {
  await guard.finish(browser);
}
