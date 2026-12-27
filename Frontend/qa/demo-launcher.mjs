/** Read-only smoke test of the prepared launcher and real connected workspaces. */
import { chromium } from 'playwright';
import { mkdir, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';

const output = new URL('./artifacts/', import.meta.url);
await mkdir(output, { recursive: true });
const report = { checks: [], errors: [] };
const browser = await chromium.launch({
  executablePath: process.env.CHROME_EXECUTABLE || '/opt/brave-bin/brave',
  headless: true, args: ['--no-sandbox', '--disable-dev-shm-usage'],
});
let page;
try {
  const context = await browser.newContext({ viewport: { width: 1440, height: 1000 }, colorScheme: 'dark' });
  context.on('page', p => p.on('pageerror', e => report.errors.push(e.message)));
  page = await context.newPage();
  page.setDefaultTimeout(35000);
  await page.goto('http://127.0.0.1:8765/start');
  await page.getByRole('link', { name: 'Download release APK', exact: true }).waitFor();
  await page.getByText('ERPNext is ready. Open either connected workspace.', { exact: true }).waitFor();
  const apk = await context.request.head('http://127.0.0.1:8765/android/sarathy-demo.apk');
  assert.equal(apk.status(), 200);
  assert.equal(Number(apk.headers()['content-length']), 100312319);
  const hostile = await context.request.post('http://127.0.0.1:8765/_demo/start-erpnext', {
    headers: { Origin: 'https://unrelated.example' },
  });
  assert.equal(hostile.status(), 403);
  assert.equal((await context.request.get('http://127.0.0.1:8765/demo/start.py')).status(), 404);
  report.checks.push('Launcher serves the real APK, detects ERPNext and rejects cross-origin start requests/source reads');
  await page.screenshot({ path: new URL('demo-launcher-dark.png', output).pathname, fullPage: true });
  await page.setViewportSize({ width: 390, height: 844 });
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth > innerWidth + 1), false);
  await page.screenshot({ path: new URL('demo-launcher-mobile-dark.png', output).pathname, fullPage: true });
  await page.setViewportSize({ width: 1440, height: 1000 });

  await page.goto('http://127.0.0.1:8766/');
  await page.getByRole('button', { name: 'Fill demo credentials', exact: true }).click();
  await page.getByRole('button', { name: 'Continue securely', exact: true }).click();
  await page.getByRole('button', { name: 'Verify & open workspace', exact: true }).waitFor();
  await page.getByRole('textbox').fill('246810');
  await page.getByRole('button', { name: 'Verify & open workspace', exact: true }).click();
  const nav = page.getByRole('navigation', { name: 'Main navigation' });
  await nav.waitFor();
  await page.getByText('Permanent demo school · server data', { exact: true }).waitFor();
  await nav.getByRole('button', { name: 'Students & Parents', exact: true }).click();
  await page.getByRole('heading', { name: 'Students & Parents', exact: true }).waitFor();
  await page.screenshot({ path: new URL('demo-connected-school-dark.png', output).pathname, fullPage: true });
  await page.reload();
  await nav.waitFor();
  report.checks.push('Bundled School Administrator signs in through the local Frappe proxy, loads real students and restores its server session');

  const login = await context.request.post('http://127.0.0.1:8001/api/method/login', {
    form: { usr: 'platform@sarathy.demo', pwd: 'Sarathy@123' },
  });
  assert.equal(login.status(), 200);
  await page.goto('http://127.0.0.1:8001/desk/sarathy-platform');
  await page.getByLabel('Verification code', { exact: true }).fill('246810');
  await page.getByRole('button', { name: /Verify & open workspace/ }).click();
  const desk = page.getByRole('navigation', { name: 'Platform navigation' });
  await desk.waitFor();
  await page.getByLabel('Colour theme').selectOption('dark');
  await desk.getByRole('button', { name: 'Schools', exact: true }).click();
  await page.getByRole('heading', { name: 'Schools', exact: true }).waitFor();
  await page.screenshot({ path: new URL('demo-native-erpnext-dark.png', output).pathname, fullPage: true });
  report.checks.push('Actual native ERPNext platform demo account completes MFA and opens the custom Schools workspace');
  assert.deepEqual(report.errors, []);
  report.ok = true;
} catch (error) {
  report.ok = false;
  report.failure = String(error);
  report.visibleText = await page?.locator('body').innerText().then(s => s.slice(0, 1500)).catch(() => '');
  await page?.screenshot({ path: new URL('demo-launcher-failure.png', output).pathname, fullPage: true }).catch(() => {});
  console.error(error);
  process.exitCode = 1;
} finally {
  await browser.close();
  await writeFile(new URL('demo-launcher-check.json', output), JSON.stringify(report, null, 2) + '\n');
  console.log(JSON.stringify(report, null, 2));
}
