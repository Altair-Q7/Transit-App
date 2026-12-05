# Local frontend checks

These tools cover two modes: the original browser-local preview and the connected Frappe workspace. Select the matching check below; the local preview scripts are not Frappe integration tests.

Install with `npm ci` in this folder. The browser executable defaults to `/opt/brave-bin/brave`; set `CHROME_EXECUTABLE` for another Chromium browser. Scripts use the existing browser instead of downloading one.

`generate-brand.mjs` renders the code-drawn SVG into local brand and Android launcher assets. It never edits the original `Design/` or `Assets/` files.

## Browser-local preview

Start the web app with `npm run dev` in `../web`, then run `npm test` here. `smoke.mjs` signs in to both roles, visits every main page at 1440px and 390px, checks for page overflow and JavaScript errors, and exercises trip confirmations, partial vehicle drafts and invitation-based school activation. It records local screenshots and JSON results in ignored `artifacts/`.

## Connected Frappe web checks

`frappe-web.mjs` uses the running React app and real Frappe API, verifies session restoration, a persistent vehicle draft, required document fields after reload, actual PNG upload and byte-identical private download, anonymous and cross-school denial, and both administrator navigation menus at 1440px and 390px. It records dark screenshots, request statuses and authorization presence (never tokens), and checks page overflow and JavaScript errors. Public OpenStreetMap tiles are expected network traffic.

Run with the React app configured for Frappe and the Frappe gateway available at port 8001:

```bash
SCHOOL_SESSION_FILE=/absolute/private/school-session.json \
PLATFORM_SESSION_FILE=/absolute/private/platform-session.json \
node frappe-web.mjs
```

Session files must be private, mode 600 AuthSession JSON, and belong to authorized demo accounts. The script refreshes them and saves the rotated sessions in `/tmp/sarathy-web-school-session.json` and `/tmp/sarathy-web-platform-session.json`; use these paths for another run. Omit the variables to exercise password and MFA sign-in instead. Repeated new logins are rate limited. Do not reset authentication protections for QA.

The connected workflow intentionally retains its clearly marked `WEB-QA-261204` vehicle and document in the permanent demo, and reuses them on later runs. It does not reset school data. Set `PAGES_ONLY=1` for read-only navigation and theme checks without creating or changing school records. Set `BASE_URL`, `API_URL`, or `CHROME_EXECUTABLE` for other local endpoints. Reports are `artifacts/frappe-web-check.json` and `artifacts/frappe-web-pages-check.json`.

The map check requires a visible MapLibre canvas, real stop markers, dark basemap, and no map error. Address lookup and road routing are separate Geoapify operations and require a server provider key; the script does not claim them as verified when no key is configured.

## Android browser-independent checks

`android_smoke.py` uses an already authorised adb connection to the installed `in.sarathy.schooldemo` package. It restarts the app with the fictional in-memory scenario, signs in through the selected role's local password/OTP flow, then tests the website-style drawer and exact primary page headings. It records **pages**, not the old bottom-navigation tabs.

Run from this folder after building and installing the current APK. The longer administration menus can be checked in chunks to keep individual runs short:

```bash
python android_smoke.py --role 'School Administrator' --pages 1-6 --dark
python android_smoke.py --role 'School Administrator' --pages 7-11 --dark
python android_smoke.py --role 'Fleet Manager' --pages 1-5 --dark
python android_smoke.py --role 'Fleet Manager' --pages 6-10 --dark
python android_smoke.py --role Driver --dark
python android_smoke.py --role Attendant --dark
python android_smoke.py --role 'Parent / Guardian' --dark
```

`--pages START-END` selects an inclusive, one-based range in that role's menu. Omit it to check every destination in one run. Chunk reports have distinct names, such as `artifacts/android-smoke-school-administrator-dark-pages-1-6.json`, so later runs do not overwrite earlier chunks. Every run verifies Dashboard during login and returns there at the end. Combine the successful chunks' `roles[].pages` values to assess full menu coverage. The report also records the requested range's labels, and identifies the drawer format with `schema_version: 2` and `navigation: workspace-drawer`.

The School Administrator menu follows the website's eleven sections: Dashboard; Students & Parents; Staff Management; Fleet & Vehicles; Routes & Stops; Trip Scheduling; Trip Monitoring; Maintenance; Announcements; Incidents & Reports; School Settings. When their pages are included, the script also opens the staff invitation and five-stage vehicle registration screens. Other roles use their own scoped menus; Attendant has no tracking destination and Parent has no incident-reporting destination.

The script resets the drawer scroll before each selection, checks that the drawer closes, and matches the exact page heading rather than the breadcrumb. Screenshots include each role's dashboard and drawer. It checks application focus before input or screenshots and stops if another app has focus. Cached UI hierarchy reads reduce repeated device dumps; each input invalidates the cache.

Configure `ADB`, `BASE_URL` or `CHROME_EXECUTABLE` when local tool paths differ. Run `python android_smoke.py --help` to inspect Android options without contacting the device. See `../docs/verification.md` for checks actually completed and their limits.

`--dark` enables Dark appearance through the actual App preferences switch and verifies its checked state before workspace screenshots/page traversal. Reports record `theme: dark` and use a `-dark` filename suffix. The initial credential entry uses the fresh process's default appearance; dark password/OTP and welcome contrast are covered separately in Flutter widget tests. Dark staff runs also open the personal-document screen, and monitoring views have extra screenshots.
