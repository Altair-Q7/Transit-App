# Offline demo and repository verification

Verified on 27 December 2026 from the `f55e3f7` foundation. The active backend is
Frappe + ERPNext; the Flutter/React connected adapters remain available.

| Check | Actual result |
| --- | --- |
| Flutter analysis | Clean |
| Flutter suite | 76 passed; one optional live test skipped in the ordinary suite |
| Opt-in connected Flutter test | Separately run against the existing Frappe server; all five roles passed |
| React suite | 34 tests passed across eight files |
| Android builds | Offline 1.3.0+5 and connected release builds completed |
| Offline APK inspection | Separate `in.sarathy.schooldemo.offline` identity; signature verifies; no Internet or device-location permission |
| Android offline workflow | Android 16 emulator, airplane mode, Wi-Fi/data disabled: all five logins, persisted announcement, independent crew presence/start/completion and Parent trip history passed across cold starts |
| Final APK update | Updated release installed over the workflow-tested build; cold sign-in, dark theme and completed-trip SQLite data retained with networking still disabled |
| Connected APK inspection | Original `in.sarathy.schooldemo` identity and connected network/GPS permissions retained |
| Browser offline workflow | Networking disabled: cached reload, school edit, both administrator logins, cross-tab suspension/reactivation, fresh browser process and retained school data passed |
| Browser request check | No backend calls, external requests or page errors in the offline workflow |
| Prepared launcher | Real APK download, narrow local proxy, connected school sign-in/session restore and actual native ERPNext MFA/Schools page passed |
| Native startup safety | Six launcher tests passed; healthy ERPNext reuse and read-only availability checked against the actual local server |
| Packaged Desk assets | Production source/runtime reproduction check passed |
| Isolated backend | Fresh source-packaged image, repeated setup without a worker, real HTTP and all 50 identity/tracking/workflow/platform groups passed; isolated resources cleaned |

The browser screenshots and Android run report are written by the reproducible
scripts in `Frontend/qa/` to ignored `Frontend/qa/artifacts/`. The offline browser
and Android maps are explicitly illustrative; no offline demonstration is claimed
to measure actual GPS, compute real arrival times or synchronize separate devices.
The physical phone reported USB debugging as unauthorised; this release's device
checks used the emulator. No new physical-phone installation is claimed.
Per-account notification persistence is covered with both explicit and default
account selection. The ordinary Flutter suite was rerun after that regression fix.

## Reproduce

- `flutter analyze` and `flutter test` in `Frontend/mobile/`.
- `npm test`, `npm run build` and `npm run build:demo` in `Frontend/web/`.
- Start `demo/start.py`, then run `node demo-launcher.mjs` in `Frontend/qa/`.
- Run `BASE_URL=http://127.0.0.1:8765/ node offline-web.mjs` there for browser
  networking-off verification using a disposable browser profile.
- On an explicitly chosen, idle Android emulator in airplane mode with Wi-Fi and
  mobile data disabled, install the offline APK, then run
  `python offline_android.py --serial <emulator-serial> --reset-demo`. The reset
  clears only the separately installed offline demo's disposable test data.
- `python3 Backend/scripts/ci-backend.py` creates and cleans its own disposable
  Docker project. It does not reset the permanent St. Carlos database.

Current GitHub results and downloadable build artifacts are on the repository's
[Checks workflow](https://github.com/Altair-Q7/Transit-App/actions/workflows/ci.yml).
The ready-folder packaging job runs only after all three verification jobs pass.

## Preservation and limits

The original `Docs/`, `Design/`, `Assets/` and `Test Results/` files were compared
against their original blob IDs and preserved. A verified full Git bundle and
per-file archives precede cleanup. This is a forward source cleanup; no published
history, author attribution, live database or unrelated Docker deployment is reset.

The existing production gaps remain: non-demo staff binary uploads, vehicle photo
persistence, multi-school selection, ETA/proximity/geofence/deviation calculations
and long-shift Android reliability. Public hosting is not configured by this work.
