import { chromium } from 'playwright';
import { mkdir, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';

const base = process.env.BASE_URL || 'http://127.0.0.1:5173';
const out = new URL('./artifacts/', import.meta.url);
await mkdir(out, { recursive: true });
const browser = await chromium.launch({ executablePath: process.env.CHROME_EXECUTABLE || '/opt/brave-bin/brave', headless: true, args: ['--no-sandbox'] });
const result = { pages: [], workflows: [], errors: [], externalRequests: [] };
try {
  for (const platform of [false, true]) {
    const context = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
    const page = await context.newPage();
    page.on('pageerror', e => result.errors.push(e.message));
    page.on('request', r => { if (/^https?:/.test(r.url()) && new URL(r.url()).origin !== new URL(base).origin) result.externalRequests.push(r.url()); });
    await page.goto(base);
    if (platform) await page.getByRole('button', { name: 'Platform admin', exact: true }).click();
    await page.getByRole('button', { name: /Fill demo credentials/ }).click();
    await page.getByRole('button', { name: 'Continue securely', exact: true }).click();
    await page.getByRole('textbox').fill('246810');
    await page.getByRole('button', { name: 'Verify & open workspace', exact: true }).click();
    const nav = page.getByRole('navigation', { name: 'Main navigation' });
    await nav.waitFor();
    result.workflows.push(`${platform ? 'Platform' : 'School'} password and OTP sign in`);
    const labels = await nav.getByRole('button').allTextContents();
    for (const width of [1440, 390]) {
      await page.setViewportSize({ width, height: 1000 });
      for (let i = 0; i < labels.length; i++) {
        if (width === 390) await page.getByRole('button', { name: 'Open navigation', exact: true }).click();
        await nav.getByRole('button').nth(i).click();
        await page.locator('main').waitFor();
        const overflow = await page.evaluate(() => document.documentElement.scrollWidth > window.innerWidth + 1);
        assert.equal(overflow, false, `${platform ? 'Platform' : 'School'} ${labels[i]} overflows at ${width}px`);
        result.pages.push({ role: platform ? 'Platform' : 'School', page: labels[i], width });
      }
      await page.screenshot({ path: new URL(`${platform ? 'platform' : 'school'}-${width}.png`, out).pathname, fullPage: true });
    }
    await page.setViewportSize({ width: 1440, height: 1000 });
    const go = async label => nav.getByRole('button', { name: label, exact: true }).click();
    if (!platform) {
      await go('Dashboard');
      await page.getByRole('button', { name: 'View TRP-1042', exact: true }).click();
      let d = page.getByRole('dialog');
      const start = d.getByRole('button', { name: 'Simulate driver starting trip' });
      assert.equal(await start.isDisabled(), true);
      await d.getByRole('button', { name: /Driver presence/ }).click();
      assert.equal(await start.isDisabled(), true);
      await d.getByRole('button', { name: /Attendant presence/ }).click();
      await start.click();
      await d.getByRole('button', { name: /Driver End Trip/ }).click();
      await d.getByText('Pending Completion', { exact: true }).waitFor();
      await d.getByRole('button', { name: /Attendant completion/ }).click();
      await d.getByText('Completed', { exact: true }).waitFor();
      await page.keyboard.press('Escape');
      result.workflows.push('Independent trip presence, start, pending completion and completion');
      await go('Fleet & Vehicles');
      await page.getByRole('button', { name: 'Register vehicle', exact: true }).click();
      d = page.getByRole('dialog');
      await d.getByLabel('Registration number', { exact: true }).fill('DEMO-TEST-1234');
      await d.getByRole('button', { name: 'Save draft & close', exact: true }).click();
      await page.getByText('DEMO-TEST-1234', { exact: true }).waitFor();
      result.workflows.push('Partial vehicle registration saves as a draft');
    } else {
      await go('Schools');
      await page.getByRole('button', { name: 'Invite a school', exact: true }).click();
      let d = page.getByRole('dialog');
      for (const [label, value] of Object.entries({ 'School name': 'QA Fictional School', 'City / region': 'Kochi', 'Initial administrator name': 'QA Administrator', 'Administrator email': 'qa@fictional.demo' })) await d.getByLabel(label, { exact: true }).fill(value);
      await d.getByRole('button', { name: 'Create local invitation', exact: true }).click();
      await page.getByRole('button', { name: 'QA Fictional School', exact: true }).click();
      d = page.getByRole('dialog');
      assert.equal(await d.getByRole('button', { name: 'Activate school', exact: true }).isDisabled(), true);
      await d.getByRole('button', { name: 'Simulate complete invitation onboarding', exact: true }).click();
      await d.getByRole('button', { name: 'Activate school', exact: true }).click();
      await d.getByText('Active', { exact: true }).waitFor();
      result.workflows.push('School invitation requires onboarding before activation');
    }
    await context.close();
  }
  assert.deepEqual(result.errors, []);
  assert.deepEqual(result.externalRequests, []);
  console.log(JSON.stringify({ pages: result.pages.length, workflows: result.workflows, errors: result.errors, externalRequests: result.externalRequests }, null, 2));
} catch (error) {
  result.failure = String(error);
  console.error(error);
  process.exitCode = 1;
} finally {
  await writeFile(new URL('web-smoke.json', out), JSON.stringify(result, null, 2));
  await browser.close();
}
