# Connected application verification

Updated **5 December 2026**, Asia/Kolkata. This record concerns the custom Frappe + ERPNext backend and its connected clients. It supersedes the current-status claims in the [historical frontend-only record](../../Frontend/docs/verification.md), which remains evidence for the older preview build.

The [complete application blueprint](../../Frontend/docs/blueprint/Sarathy-Application-Blueprint.docx) was completed first on 5 December, before the security/recovery continuation. It explains the architecture, all six roles, 24 custom record types and completion procedures. The [development checklist](../../Frontend/docs/development-checklist.md) records subsequent progress.

## Checks repeated on 5 December

| Check | Actual result and evidence |
| --- | --- |
| Blueprint | 17 pages rendered and individually inspected; 13 internal navigation targets, five source hyperlinks, two diagrams. `Frontend/qa/artifacts/blueprint-check.json` |
| Identity | 7 real Frappe/MariaDB groups passed. `Backend/artifacts/test-identity.log` |
| GPS server rules | 10 real groups passed, including sample validation, replay, tenant scope and immutable completed journeys. `Backend/artifacts/test-tracking.log` |
| School/trip workflows | 16 real groups passed, including school-local dates across UTC midnight, private documents, idempotency, overlaps, independent crew confirmation and multi-school suspension. `Backend/artifacts/test-workflows.log` |
| Native ERPNext browser | 18 responsive page checks passed across all nine destinations; password/MFA, cookie-only denial, school lifecycle actions, actual map, reload and CSV. `Frontend/qa/artifacts/erpnext-desk-check.json` |
| React connected navigation | 40 page/width checks passed, both account flows and real dark street map; no page errors. This run used `PAGES_ONLY=1` and did not repeat the document mutation workflow. `Frontend/qa/artifacts/frappe-web-pages-check.json` |
| Flutter live integration | One opt-in test passed against the real backend for School Administrator, Fleet Manager, Driver, Attendant and Parent, including rejected unauthorised mutation and actual map resources. `Frontend/qa/artifacts/mobile-live-backend-20261205.log` |
| Connected APK checksum | Existing 1.2.0 build code 4 checksum rechecked; no Flutter source change or APK rebuild in this continuation. `Frontend/releases/CONNECTED-SHA256SUMS` |

The platform suite also passed **17 groups** with real HTTP enabled after correcting two test-fixture problems: running both configured boot hooks in order, and releasing an old MariaDB read snapshot before checking a record written through another HTTP connection. The privacy assertions were retained. All four backend suites passed their current groups, **50 groups in total**.

Native boundary regressions use harmless `frappe.ping` as a forbidden-method sentinel so ordinary DocType permissions cannot accidentally make a bypass test pass. Coverage includes JSON/form/query `cmd` conflicts, platform and school cookies, both bearer roles, effective page-name restrictions, v1 path semantics, malformed selectors, v2 denial, managed-site signup aliases and ordinary ERP Administrator access. The guard checks the method Frappe actually executes. Evidence: `Backend/artifacts/test-platform_desk.log`.

Passing browser navigation does not substitute for these API denial tests. Recovery testing then found an unnecessary repeated Module Profile save could fail while its native background-update lock remained. Provisioning now skips unchanged Role and Module Profile saves. A new regression proves repeated calls preserve both modification timestamps, and all 17 platform groups pass after this correction. The isolated fresh-install/repeat/restore drill also passed, as recorded below.

## Retained 4 December evidence

- Flutter analysis was clean, 70 tests passed with one opt-in live test skipped by default, and the release APK built. Logs: `mobile-final-analysis.log`, `mobile-final-tests.log`, `mobile-final-build.log` under frontend QA artifacts.
- React tests passed 29 cases and the production build succeeded. Logs: `web-final-tests.log`, `web-final-build.log`. The MapLibre bundle produces a size warning; this is not a failed build.
- The full browser workflow retained a clearly labelled vehicle draft, uploaded actual PNG bytes, reloaded, downloaded identical private bytes and verified anonymous/platform denial. `frappe-web-check.json` remains the mutation evidence from that run.
- Physical A142 testing verified actual GPS, approximately 1.9 m reported accuracy, two readings queued during a 35-second gateway outage, replay after restoration, independent completion and foreground collection shutdown. `android-live-gps-check.json` contains the results without personal coordinates. The test's raw personal samples were removed while its completed trip/audit history remained.
- The connected release APK was installed and its version checked on the authorised A142. This continuation does not claim a new physical-phone test.

## Recovery procedure and evidence

A fresh private native backup was created on 5 December in `Backend/artifacts/backups/20261205T044455Z/`. It contains SQL, public/private file archives and site configuration. These files contain secrets and are not release artifacts.

The new `Backend/scripts/verify-recovery.py` uses a timestamped isolated Docker project with no source bind mount or published backend ports. Its corrected image has passed a fresh ERPNext/Sarathy installation and an immediate repeated bootstrap/migration **without a worker running**, directly exercising the setup-lock correction. It compares stable St. Carlos record counts and private file hashes. The complete drill passed **9 acceptance checks**, recorded in `Backend/artifacts/recovery-check.json`: SQL/public/private/config restore and migration, retention after restart, real HTTP password/MFA/workspace access and a byte-matched 2,982,318-byte private download. All 10 private file hashes matched. St. Carlos retained 4 vehicles, 6 trips, 3 routes, 3 students and 12 memberships. Destination database credentials remained isolated while the source encryption/token keys were restored.

The verified image is `sha256:86a6a4613beb537487186f7bacad38447312c18bbd9a72506c322af7f9fb3297`, also tagged `sarathy-backend:0.2.0`. The two newly created timestamped QA projects were stopped after testing; their volumes and private diagnostics remain available. The live database was not restored or reset.

Reproduce against a private local backup folder after other QA mutations settle:

```bash
python Backend/scripts/verify-recovery.py --build --backup Backend/artifacts/backups/20261205T044455Z
```

Choose the actual desired backup folder on another machine. The helper preserves source data and retains isolated volumes/private diagnostics; stop its generated project when finished. An isolated local recovery does not verify off-server backup storage or hosted disaster recovery.

## Known implementation gaps

- Staff identity/licence binary upload is not complete in the clients/API. Non-demo staff submission expects a private File attached to Staff Profile; text/demo references can conceal this gap.
- Vehicle photographs currently store presence, not the image bytes.
- Clients lack a school chooser for accounts with multiple memberships. Backend supports `schoolId` and rejects ambiguity.
- ETA remains empty. Proximity, geofence and route-deviation alerting are not implemented. Configuring Geoapify does not supply that engine.
- Long Android shifts, background/battery policies, force-stop/reboot recovery and representative concurrent fleets need further verification.

## External configuration and release limits

Geoapify enables existing address search and bus road routing when configured privately; keyless OpenFreeMap streets already work. Real invitations/OTP require an outgoing Frappe Email Account. Public DNS, TLS, exact allowed web origins, delivery, capacity, off-server backup operations and controlled Android signing need environment-specific setup and verification.

The APK is a USB/local testing build, signed with the development certificate and using loopback API configuration. It is not a store release. No public backend deployment, hosting purchase, commit or push is claimed here. St. Carlos remains permanent; tests use and clean isolated UUID fixtures.
