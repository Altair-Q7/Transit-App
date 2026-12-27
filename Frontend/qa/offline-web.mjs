import { chromium } from 'playwright';
import { mkdtemp, mkdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import assert from 'node:assert/strict';

const base = process.env.BASE_URL || 'http://127.0.0.1:4174/';
const output = new URL('./artifacts/', import.meta.url);
await mkdir(output, { recursive: true });
const profile = await mkdtemp(path.join(tmpdir(), 'sarathy-offline-web-'));
const report = { checks: [], errors: [], externalRequests: [], apiRequests: [] };
const settings = {
  executablePath: process.env.CHROME_EXECUTABLE || '/opt/brave-bin/brave',
  headless: true, viewport: { width: 1440, height: 1000 }, colorScheme: 'dark',
  args: ['--no-sandbox', '--disable-dev-shm-usage'],
};
let context;
function observe(current) {
  current.on('page', page => page.on('pageerror', error => report.errors.push(error.message)));
  current.on('request', request => {
    const url = new URL(request.url());
    if (!['http:', 'https:'].includes(url.protocol)) return;
    if (url.origin !== new URL(base).origin) report.externalRequests.push(url.origin + url.pathname);
    if (url.pathname.includes('/api/')) report.apiRequests.push(url.pathname);
  });
}
async function signIn(page, platform = false) {
  if (platform) await page.getByRole('button', { name: 'Platform admin', exact: true }).click();
  await page.getByRole('button', { name: /Fill demo credentials/ }).click();
  await page.getByRole('button', { name: 'Continue securely', exact: true }).click();
  await page.getByLabel('Six-digit demonstration code', { exact: true }).fill('246810');
  await page.getByRole('button', { name: 'Verify & open workspace', exact: true }).click();
  await page.getByRole('navigation', { name: 'Main navigation' }).waitFor();
}
try {
  context = await chromium.launchPersistentContext(profile, settings);
  observe(context);
  let page = context.pages()[0] || await context.newPage();
  page.on('pageerror', error => report.errors.push(error.message));
  page.setDefaultTimeout(20000);
  await page.goto(base);
  await signIn(page);
  await page.locator('[data-offline-ready=true]').waitFor();
  await page.waitForFunction(() => !!navigator.serviceWorker.controller);
  const cached = await page.evaluate(async () => {
    const cache = await caches.open((await caches.keys()).find(key => key.startsWith('sarathy-offline-demo-')));
    return (await cache.keys()).map(request => new URL(request.url).pathname);
  });
  assert(cached.some(value => value.endsWith('index.html')));
  assert.equal(cached.filter(value => value.endsWith('.ttf')).length, 4);
  assert(!cached.some(value => value.includes('/api/')));
  report.cachedFiles = cached.length;
  report.checks.push('Dedicated demo caches its own static application and all four local fonts');

  await context.setOffline(true);
  await page.reload();
  await page.getByRole('heading', { name: /Good morning/ }).waitFor();
  await page.getByRole('img', { name: /Illustrative local route map/ }).waitFor();
  const nav = page.getByRole('navigation', { name: 'Main navigation' });
  await nav.getByRole('button', { name: 'School Settings', exact: true }).click();
  const schoolName = 'St. Carlos Offline Browser QA';
  await page.getByLabel('School name', { exact: true }).fill(schoolName);
  await page.getByRole('button', { name: 'Save school profile', exact: true }).click();
  await page.locator('.profile-button').click();
  await page.getByRole('button', { name: /Sign out \/ switch demo role/ }).click();
  await signIn(page, true);
  await nav.getByRole('button', { name: 'Schools', exact: true }).click();
  await page.getByRole('button', { name: schoolName, exact: true }).waitFor();
  report.checks.push('With browser networking disabled, reload, school edits and both account logins retain one shared dataset');

  const school = await context.newPage();
  await school.addInitScript(() => sessionStorage.setItem('sarathy-web-role', 'School Administrator'));
  await school.goto(base);
  await school.getByRole('heading', { name: /Good morning/ }).waitFor();
  await page.getByRole('button', { name: schoolName, exact: true }).click();
  await page.getByLabel('Suspension reason', { exact: true }).fill('Offline shared-role test');
  await page.getByRole('button', { name: 'Suspend school operations', exact: true }).click();
  await school.getByText('School operations are suspended.', { exact: true }).waitFor();
  await page.getByLabel('Reactivation reason', { exact: true }).fill('Offline shared-role check passed');
  await page.getByRole('button', { name: 'Reactivate school', exact: true }).click();
  await school.getByText('School operations are suspended.', { exact: true }).waitFor({ state: 'hidden' });
  report.checks.push('Platform suspension/reactivation propagates to an independently open School Administrator tab while offline');
  await page.keyboard.press('Escape');
  await page.screenshot({ path: new URL('offline-web-platform-dark.png', output).pathname, fullPage: true });
  await school.screenshot({ path: new URL('offline-web-school-dark.png', output).pathname, fullPage: true });
  await school.setViewportSize({ width: 390, height: 844 });
  // Let the existing responsive drawer transition finish after desktop resize.
  await school.waitForTimeout(400);
  assert.equal(await school.evaluate(() => document.documentElement.scrollWidth > innerWidth + 1), false);
  await school.screenshot({ path: new URL('offline-web-school-mobile-dark.png', output).pathname, fullPage: true });
  await school.close();
  await context.close(); context = null;

  context = await chromium.launchPersistentContext(profile, { ...settings, offline: true });
  observe(context);
  await context.addInitScript(() => sessionStorage.removeItem('sarathy-web-role'));
  page = context.pages()[0] || await context.newPage();
  page.setDefaultTimeout(20000);
  await page.goto(base);
  await page.getByRole('heading', { name: 'Welcome back.', exact: true }).waitFor();
  await signIn(page);
  await page.getByRole('navigation', { name: 'Main navigation' }).getByRole('button', { name: 'School Settings', exact: true }).click();
  assert.equal(await page.getByLabel('School name', { exact: true }).inputValue(), schoolName);
  report.checks.push('A fresh browser process opens and signs in offline with the persisted edited school');
  assert.deepEqual(report.errors, []);
  assert.deepEqual(report.externalRequests, []);
  assert.deepEqual(report.apiRequests, []);
  report.checks.push('No page errors, external requests or backend API calls occurred');
  report.ok = true;
} catch (error) {
  report.ok = false;
  report.failure = String(error);
  report.visiblePages = await Promise.all((context?.pages() || []).map(async (p) => ({
    url: p.url(),
    headings: await p.locator('h1,h2').allTextContents().catch(() => []),
    text: (await p.locator('body').innerText().catch(() => '')).slice(0, 1200),
    savedRole: await p.evaluate(() => sessionStorage.getItem('sarathy-web-role')).catch(() => null),
  })));
  await context?.pages()[0]?.screenshot({ path: new URL('offline-web-failure.png', output).pathname, fullPage: true }).catch(() => {});
  console.error(error);
  process.exitCode = 1;
} finally {
  if (context) await context.close();
  await writeFile(new URL('offline-web-check.json', output), JSON.stringify(report, null, 2) + '\n');
  await rm(profile, { recursive: true, force: true });
  console.log(JSON.stringify(report, null, 2));
}
