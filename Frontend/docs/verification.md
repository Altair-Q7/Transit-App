# Historical frontend-only verification record

This is the **3 December frontend preview** record. Its local-state, permission and integration limitations describe that older build. For the connected Frappe + ERPNext application, current APK and later checks, use [the connected verification record](../../Backend/docs/verification.md), [release instructions](../releases/README.md) and [development checklist](development-checklist.md).

Verified on **3 December 2026**, Asia/Kolkata. This record concerns the local Sarathy school frontend demonstration.

## Automated checks

| Check | Actual result |
|---|---|
| Flutter analysis | `flutter analyze`: no issues |
| Flutter tests | `flutter test --reporter expanded`: **55 passed** |
| Android release build | `flutter build apk --release`: successful; 68.1 MB reported by Flutter |
| React regression tests | `npm test` in `web/`: **12 passed** |
| React production build | `npm run build`: TypeScript and Vite passed |

The Flutter suite retains the prior 27 workflow/navigation tests and adds 13 theme checks, six personal-document tests and nine local-invitation/account tests. Dark tests cover actual resolved text, chip, input, status and map-overlay colours; measured foreground/background contrast on the tested pairs; all 37 role/page combinations at 360px with 200% text; password/OTP validation; dropdowns; vehicle/student/staff forms; and a recorded completion-reason dialog. Welcome badges are checked in both appearances.

New workflow tests verify account-bound, expiring, single-use local invitations; chosen-password storage; email/phone normalisation across mobile roles; pending staff restrictions; own-document submission; independent school review; retained guardian approval and administrator activation gates; rejection of role mismatch; and preserving crew controls during active trips. Driver expiry parsing includes invalid calendar dates. Suspended staff cannot clear suspension by self-submission.

Logs are in ignored `qa/artifacts/flutter-analysis-dark-final.log`, `flutter-tests-dark-final.log` and `flutter-build-dark-final.log`. Reproducible tests remain in `mobile/test/`.

## Physical Android checks

The release was installed on the authorised **A142 running Android 16**. The QA runner enables Dark appearance through the real preferences switch and verifies its checked state before traversing workspace pages. Successful dark-mode runs, their selected pages and screenshots are recorded in `qa/artifacts/android-smoke-*-dark*.json`.

The initial credential entry uses a fresh demo process's default appearance. Dark-mode welcome, password/OTP error and success states are tested separately through Flutter widgets. Native smoke checks cover navigation, listed form openings and visible rendering; they do not establish exhaustive field/device coverage or real road/GPS behavior.

**All 37 primary role/page checks passed** across all five mobile roles.

| Role | Verified native dark pages |
|---|---|
| School Administrator | 11 of 11 |
| Fleet Manager | 10 of 10 |
| Driver | 6 of 6 |
| Attendant | 5 of 5 |
| Parent / Guardian | 5 of 5 |

The School Administrator staff-invitation and vehicle-wizard screens opened and returned correctly. Driver, Attendant and Fleet Manager personal documents opened in dark mode; monitoring and appearance screens have additional screenshots. The app was left on the School Administrator dashboard with Dark appearance enabled. See `qa/artifacts/android-dark-summary.json` for merged page coverage. These native runs do not claim a complete manual field-by-field test of every workflow.

## Release artifact

- `Frontend/releases/sarathy-frontend-demo-release.apk`
- Application **Sarathy School Demo**, package `in.sarathy.schooldemo`
- Version **1.1.0 (3)**
- SHA-256: `b090ec1205ceb998b33fe6107ad626eb618a6e14a0838af0005f20287d49d526`
- Minimum Android API 24; target/compile API 36
- APK signature verified with `apksigner`. This optimised release-mode installation artifact uses the local **Android Debug** development certificate; production signing is separate.
- `aapt` shows no INTERNET or device location permission. The package's internal non-exported receiver permission remains.

`releases/build-info.json` and `SHA256SUMS` identify the current artifact. Device equality is checked against the installed `base.apk`.

## Scope and remaining limits

All workflows use local fictional data. The mobile scenario clock remains 23 November 2026 for consistent trips/expiry examples; that is distinct from this verification date. Mobile state resets with a new process. Web data uses browser local storage, and the two demonstrations do not synchronise.

Documents are simulated references and supplied illustrations. There is no real file upload, authenticated backend, database, SMS/email, push provider, GPS capture or external map integration. Local client guards demonstrate the intended interactions and do not replace server-side authorisation, tenant isolation or secure identity/token storage.

The web interface remains light-only; this pass does not claim a web dark-mode feature. Its unchanged source passed its regression suite and production build. The earlier 40 browser page/viewport checks are historical baseline evidence, not a newly repeated browser run.

## Source preservation and toolchain

All implementation changes are inside `Frontend/`. Protected-folder fingerprints are recorded in `qa/artifacts/protected-folders-dark.json`; all 216 files matched their starting SHA-256 values, with no added or removed protected files. `Backend/`, `Backup/`, `Docs/`, `Design/` and `Assets/` were not modified. Existing repository deletions from the earlier reorganisation were preserved. No deployment, commit or push was performed.

Flutter 3.44.2 / Dart 3.12.2, Java 17, Android build tools 36.0.0, Node 26.13.1, React 19, TypeScript 5.8, Vite 6.4.6 and Vitest 3.2.7. Runtime fonts and images are bundled locally.
