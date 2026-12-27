# Sarathy

Sarathy is a school transportation and fleet management application. Flutter
provides the Android experience, React/TypeScript provides the school web portal,
and a customised native ERPNext Desk workspace serves Platform Super Administrators.
The shared backend is a custom Frappe application installed alongside ERPNext.

The connected application supports school accounts, role-scoped records, fleet
and trip workflows, private vehicle documents, real street maps and Driver GPS.
The offline demonstration uses fictional St. Carlos records and local workflows.
It is a development/testing application; remaining production work is recorded in
the [development checklist](Frontend/docs/development-checklist.md).

## Repository structure

| Folder | Purpose |
| --- | --- |
| `Frontend/mobile/` | Flutter Android app, local demo state and connected API adapter |
| `Frontend/web/` | React school portal and browser demo |
| `Frontend/erpnext-desk/src/` | Authoritative Super Administrator Desk JavaScript/CSS |
| `Frontend/shared/` | Shared fictional scenario and design assets |
| `Frontend/docs/` | Blueprint, development notes and verification records |
| `Frontend/releases/` | Build metadata and install instructions; binaries stay outside Git |
| `Backend/frappe-bench-app/` | Installable Sarathy Frappe application and packaged Desk assets |
| `Backend/scripts/`, `tests/`, `deploy/` | Setup, real integration tests and Docker hosting |
| `Docs/`, `Design/`, `Assets/`, `Test Results/` | Original requirements, references, branding and retained evidence |

The retired FastAPI prototype was archived with verified hashes before removal
from the active tree. Its source remains in Git history. See
[repository maintenance](Frontend/docs/repository-maintenance.md) for the cleanup
record and recovery instructions.

## Run the offline demonstration

The prepared everyday demo lives in [`demo/`](demo/README.md): install the Android
APK there or run `python3 demo/start.py`. Its landing page has the offline website,
actual custom ERPNext Super Administrator and connected School Administrator
links, with demo credentials and server status. Generated builds stay out of Git;
the folder's preparation script and CI produce a ready-to-use ZIP.

The Android demo is built separately from the connected application, with its own
package and local dataset. It needs no backend or provider key. Switch between
the seeded role accounts on the same installation to exercise the shared school
workflows. A local reset restores the fictional scenario.

```bash
cd Frontend/mobile
flutter pub get
flutter run --dart-define=SARATHY_OFFLINE_DEMO=true
```

For the browser demonstration:

```bash
cd Frontend/web
npm ci
npm run build:demo
```

The result is `dist-demo/`. See [demo and release instructions](Frontend/releases/README.md)
for installation, accounts and offline use. Local demo data is shared between
roles on that installation/browser; separate devices do not synchronise while
disconnected. Demo tracking is a labelled simulation.

## Run the connected application

Install Docker and Docker Compose, then run from the repository root:

```bash
python3 Backend/scripts/setup-local.py
```

This creates or resumes the `sarathy` stack while preserving its existing site and
database volumes. Native ERPNext is available at `http://127.0.0.1:8001`; the
platform workspace is `/desk/sarathy-platform`. Then start React:

```bash
cd Frontend/web
npm ci
VITE_API_BASE_URL=http://127.0.0.1:8001 VITE_API_PROVIDER=frappe npm run dev
```

For a USB-connected Android phone, run `adb reverse tcp:8001 tcp:8001`, then from
`Frontend/mobile/`:

```bash
flutter run --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
```

See [frontend setup and demo accounts](Frontend/README.md),
[backend setup](Backend/README.md), [the API contract](Backend/docs/api-contract.md)
and [hosting/recovery](Backend/docs/hosting.md).

## Checks

From `Frontend/mobile/`, run `flutter analyze` and `flutter test`.
From `Frontend/web/`, run `npm test`, `npm run build` and `npm run build:demo`.
From the repository root, verify the packaged native Desk assets with:

```bash
python3 Backend/scripts/sync-desk-assets.py --check
```

That check requires `npm ci` in `Frontend/web/`. Regenerate stale deployment
copies with the same script without `--check`; edit their authoritative sources
inside `Frontend/erpnext-desk/src/`.

To reproduce GitHub's real backend integration job:

```bash
python3 Backend/scripts/ci-backend.py
```

The runner creates a uniquely named, disposable Docker project, installs ERPNext
and Sarathy, repeats migration and runs all four Frappe/MariaDB suites. It opens
no host ports and removes only its own test volumes. It does not use the running
development database. Native setup diagnostics stay private because they can
contain credentials.

GitHub Actions checks Flutter, builds the offline Android demo, checks/builds the
React apps and verifies the packaged Desk assets. APK/web outputs are downloadable
workflow artifacts rather than committed binaries. The old Render blueprint and
obsolete lowercase folder checks have been removed from CI.
