import { chromium } from "../../qa/node_modules/playwright/index.mjs";
import { mkdir, writeFile } from "node:fs/promises";
const origin = process.argv[2] ?? "http://127.0.0.1:5178";
const directory = new URL("../artifacts/", import.meta.url);
await mkdir(directory, { recursive: true });
const browser = await chromium.launch({
  executablePath: process.env.CHROME_EXECUTABLE ?? "/opt/brave-bin/brave",
  headless: true,
  args: [
    "--no-sandbox",
    "--enable-unsafe-swiftshader",
    "--use-angle=swiftshader",
  ],
});
const context = await browser.newContext({
  viewport: { width: 1440, height: 1000 },
  colorScheme: "dark",
});
const page = await context.newPage();
const errors = [];
page.on("pageerror", (e) => errors.push(e.message));
const report = { origin, checks: [], pageErrors: errors };
const check = (name, extra = {}) => {
  report.checks.push({ name, ...extra });
  console.log(name);
};
try {
  await page.goto(origin);
  await page
    .getByRole("button", { name: /Fill demo credentials/ })
    .click({ timeout: 12000 });
  await page.getByRole("button", { name: "Continue securely" }).click();
  await page.getByLabel("Six-digit verification code").fill("246810");
  await page.getByRole("button", { name: "Verify & open workspace" }).click();
  await page.getByRole("heading", { name: /Welcome,/ }).waitFor();
  check("Server sign-in and MFA opened school workspace");
  await page.locator(".maplibregl-canvas").first().waitFor({ timeout: 45000 });
  await page.locator(".sarathy-stop").first().waitFor({ timeout: 45000 });
  await page.waitForTimeout(2000);
  const mapStatus = await page.locator(".connected-map").first().innerText();
  if (!mapStatus.includes("© OpenStreetMap contributors"))
    throw Error("Missing OSM attribution");
  check("MapLibre canvas and OSM attribution visible in dark map mode", {
    mapStatus,
  });
  await page.screenshot({
    path: new URL("connected-dark-map-desktop.png", directory).pathname,
    fullPage: true,
  });
  await page
    .getByRole("button", { name: "Trip Scheduling", exact: true })
    .click();
  await page.locator('button[aria-label^="View TRP-"]').first().click();
  const trip = page.getByRole("dialog");
  if (await trip.getByRole("button", { name: /Simulate/ }).count())
    throw Error(
      "Connected school administrator has crew impersonation controls",
    );
  check(
    "Trip displays independent crew confirmations without impersonation controls",
  );
  await trip.getByRole("button", { name: "Close dialog" }).click();
  await page
    .getByRole("button", { name: "Announcements", exact: true })
    .click();
  await page.getByRole("button", { name: "New announcement" }).click();
  const editor = page.getByRole("dialog");
  const title = `Web connection check ${new Date().toISOString()}`;
  await editor.getByLabel("Announcement title").fill(title);
  await editor
    .getByLabel("Message", { exact: true })
    .fill("Persistent demo frontend integration check.");
  await editor.getByRole("button", { name: "Save announcement draft" }).click();
  await editor.waitFor({ state: "hidden" });
  await page.getByText(title, { exact: true }).waitFor();
  check("Announcement draft saved through server command");
  await page.reload();
  await page.getByRole("heading", { name: /Welcome,/ }).waitFor();
  await page
    .getByRole("button", { name: "Announcements", exact: true })
    .click();
  await page.getByText(title, { exact: true }).waitFor();
  check(
    "Refresh token restored session and persisted draft survived browser reload",
  );
  await page.getByText(title, { exact: true }).click();
  await page
    .getByRole("dialog")
    .getByRole("button", { name: /Publish/ })
    .click();
  await page
    .getByRole("dialog")
    .getByText("Published", { exact: true })
    .waitFor();
  check("School published announcement with acknowledged server status");
  await page
    .getByRole("dialog")
    .getByLabel(/Withdrawal reason/)
    .fill("Completed web integration check");
  await page
    .getByRole("dialog")
    .getByRole("button", { name: /Withdraw/ })
    .click();
  await page
    .getByRole("dialog")
    .getByText("Withdrawn", { exact: true })
    .waitFor();
  check("Published demo announcement withdrawn with recorded reason");
  await page
    .getByRole("dialog")
    .getByRole("button", { name: "Close dialog" })
    .click();
  await page
    .getByRole("button", { name: "Routes & Stops", exact: true })
    .click();
  await page.getByRole("button", { name: "Create route" }).click();
  const route = page.getByRole("dialog");
  await route
    .getByRole("region", { name: "Route stop position picker" })
    .waitFor();
  const canvas = route.locator(".maplibregl-canvas");
  await canvas.waitFor();
  await page.waitForTimeout(1500);
  await canvas.click({ position: { x: 220, y: 190 } });
  const coordinate = await route
    .getByLabel("Map coordinates")
    .first()
    .inputValue();
  if (!/^-?\d+\.\d+, -?\d+\.\d+$/.test(coordinate))
    throw Error("Map click did not set coordinate");
  check(
    "Route editor selected real latitude and longitude from MapLibre click",
    { coordinate },
  );
  await route.getByRole("button", { name: "Cancel", exact: true }).click();
  await page.setViewportSize({ width: 390, height: 844 });
  await page.screenshot({
    path: new URL("connected-mobile.png", directory).pathname,
    fullPage: true,
  });
  const overflow = await page.evaluate(
    () => document.documentElement.scrollWidth > innerWidth,
  );
  if (overflow) throw Error("Page overflows mobile viewport");
  check("390px mobile layout does not overflow");
  if (errors.length) throw Error("Browser page errors: " + errors.join("; "));
} catch (error) {
  report.failure = error.message;
  await page.screenshot({
    path: new URL("connected-failure.png", directory).pathname,
    fullPage: true,
  });
  console.error(error);
  process.exitCode = 1;
} finally {
  await writeFile(
    new URL("connected-browser-report.json", directory),
    JSON.stringify(report, null, 2),
  );
  await browser.close();
}
