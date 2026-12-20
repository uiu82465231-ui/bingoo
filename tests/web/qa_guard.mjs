// 4W-05E E2 · shared guard for Web QA scripts: bounded waits, a wall-clock watchdog and a first-failure diagnostic.
// A stuck step must end the script with exit code 1 and one useful line (step label, game state, fps), never a raw
// 240 s Playwright TimeoutError and never silence until the 90 min job timeout.
//   const g = createGuard({ name: 'SAVE QA', budgetMs, pages: () => [a, b] });
//   g.step('open tab A');                       // label shown in every diagnostic
//   await g.wait(page, () => cond, { label, timeout }); // bounded waitForFunction, diagnostic + exit 1 on timeout
//   await g.finish(browser);                    // bounded browser.close()
export const bounded = (p, ms, label) =>
  Promise.race([p, new Promise((_, rej) => setTimeout(() => rej(new Error(`${label} timed out after ${ms} ms`)), ms))]);

export function createGuard({ name, budgetMs = Number(process.env.QA_GUARD_BUDGET_MS) || 25 * 60 * 1000, pages = () => [], exit = process.exit }) {
  const t0 = Date.now();
  let current = 'start';
  let ended = false;
  const elapsed = () => Math.round((Date.now() - t0) / 1000);
  // Read-only snapshot, one bounded evaluate per page, single short line.
  const snapshot = async () => {
    const out = [];
    for (const p of pages()) {
      try {
        out.push(await bounded(p.evaluate(() => {
          const s = window.__starlit ?? {};
          return { pos: s.pos, prompt: s.prompt, toast: s.toast, anim: s.anim, fps: s.fps, loc: s.location };
        }), 3000, 'snapshot'));
      } catch (e) { out.push({ snapshot_error: String(e.message ?? e) }); }
    }
    return out;
  };
  const abort = async (why) => {
    if (ended) return;
    ended = true;
    const snap = JSON.stringify(await snapshot());
    const slow = /"fps":\s*([0-4])\b/.test(snap) ? ' (runner looks slow: fps < 5)' : '';
    console.log(`FAIL step="${current}" t+${elapsed()}s — ${why}${slow}`);
    console.log(`DIAG[${name} first failure] ${snap}`);
    console.log(`WEB ${name}: ABORTED at step "${current}"`);
    exit(1);
  };
  const timer = setTimeout(() => { abort(`watchdog: script budget of ${Math.round(budgetMs / 1000)} s exhausted`); }, budgetMs);
  timer.unref?.();
  return {
    step(label) { current = label; },
    async wait(page, fn, { label = current, timeout = 60000, arg } = {}) {
      current = label;
      try { return await page.waitForFunction(fn, arg, { timeout }); }
      catch (e) { await abort(`waitForFunction "${label}" exceeded ${timeout} ms`); throw e; }
    },
    // Wrap the whole script body: any thrown assertion becomes a labelled failure with a snapshot.
    async run(body) {
      try { await body(); }
      catch (e) { await abort(String(e.message ?? e).split('\n')[0]); throw e; }
    },
    async finish(browser) {
      clearTimeout(timer);
      try { await bounded(browser.close(), 15000, 'browser.close'); } catch (e) { console.log(`NOTE ${e.message}`); }
    },
  };
}
