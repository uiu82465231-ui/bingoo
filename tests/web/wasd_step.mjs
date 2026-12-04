// Convert a world-space displacement into a short camera-relative key press.
export async function walkStep(page, dx, dz) {
  const yaw = await page.evaluate(() => window.__starlit.camera.yaw_deg * Math.PI / 180);
  const right = dx * Math.cos(yaw) - dz * Math.sin(yaw);
  const down = dx * Math.sin(yaw) + dz * Math.cos(yaw);
  const keys = [];
  if (Math.abs(right) > Math.abs(down) * 0.42) keys.push(right > 0 ? 'KeyD' : 'KeyA');
  if (Math.abs(down) > Math.abs(right) * 0.42) keys.push(down > 0 ? 'KeyS' : 'KeyW');
  try {
    for (const key of keys) await page.keyboard.down(key);
    await page.waitForTimeout(Math.min(650, Math.max(80, Math.hypot(dx, dz) * 185)));
  } finally {
    for (const key of keys) await page.keyboard.up(key);
  }
}
