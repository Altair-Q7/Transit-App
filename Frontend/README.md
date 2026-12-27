# Sarathy applications

Flutter Android and React/TypeScript frontends for the custom **Frappe + ERPNext** backend. St. Carlos is a permanent fictional demo school in the server database. Connected changes synchronise between the apps and survive restarts.

Start with the [complete application blueprint](docs/blueprint/Sarathy-Application-Blueprint.docx) for the architecture, all roles and development procedures. Follow the [development checklist](docs/development-checklist.md) for current progress and the [connected verification record](../Backend/docs/verification.md) for dated results and remaining gaps.

## Start the connected demo

From the repository root:

```bash
python Backend/scripts/setup-local.py
```

Then start the web app:

```bash
cd Frontend/web
npm ci
npm run dev
```

Use `VITE_API_BASE_URL=http://127.0.0.1:8001` and `VITE_API_PROVIDER=frappe` in your local Vite environment. For Android:

```bash
cd Frontend/mobile
flutter pub get
flutter run --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
```

A physical USB-connected phone needs `adb reverse tcp:8001 tcp:8001`. A deployed build should use its real HTTPS API address instead of loopback. See [backend setup and hosting](../Backend/README.md).

## Demo access

Password: `Sarathy@123`. Administrative demo verification code: `246810`.

| Role | Application | Email |
| --- | --- | --- |
| Platform Super Administrator | Custom ERPNext Desk | `platform@sarathy.demo` |
| School Administrator | Web / Android | `admin@stcarlos.demo` |
| Fleet Manager | Android | `fleet@stcarlos.demo` |
| Driver | Android | `ramesh@stcarlos.demo` |
| Attendant | Android | `anitha@stcarlos.demo` |

Other fixture drivers/attendants/parents remain in the supplied account list. Newly invited accounts activate using their own expiring invitation and contact. Contact activation does not approve staff documents or guardian relationships.

Crew presence/completion comes from independently signed-in accounts. Manager/admin accounts cannot impersonate a crew confirmation. The Driver must explicitly grant location permission. The permanent demo does not invent a live bus position when GPS is absent.

## Preview mode

The [standalone offline demo](docs/offline-demo.md) now saves a fictional school
across restarts and role changes. Build Android with
`--dart-define=SARATHY_OFFLINE_DEMO=true` to install **Sarathy Demo** alongside the
connected app. React provides `npm run build:demo` and `npm run preview:demo` for
a separate browser build with its own cached static shell.

Android roles share one SQLite dataset per installation; web administrator roles
share one browser dataset. These local copies remain separate from the server's
St. Carlos tenant. Maps and movement are explicitly simulated. Connected builds
continue to enforce server permissions and real GPS; a failed server request
never falls back to a fake save. Database reset controls stay disabled there.

## Code structure

- `erpnext-desk/src/`: custom native ERPNext Super Administrator page, scoped theme and navigation.
- `mobile/lib/data/`: models, authoritative server adapter, API client and durable GPS outbox; offline preview rules remain available for design tests.
- `mobile/lib/features/`: School Administrator, Fleet Manager, Driver, Attendant, Parent and account screens.
- `mobile/lib/core/` and `shared/`: theme, reusable controls and workspace scaffolding.
- `web/src/api/`: Frappe transport, workspace mapping and allowlisted workflow commands.
- `web/src/`: school/platform pages, editors and shared components.
- `shared/`: original fictional scenario used as a stable seed/reference, never a server reset instruction.
- `qa/` and `releases/`: verification evidence and Android installation artifacts.

Both apps retain the supplied yellow/charcoal/Poppins direction. System dark mode is supported and maps use matching day/night styles. MapLibre renders real OpenStreetMap streets through OpenFreeMap. Geoapify address search and road routing become available when its server key is configured; missing providers show an honest unavailable state.

## Checks

```bash
cd Frontend/web
npm test
npm run build
```

```bash
cd Frontend/mobile
flutter analyze
flutter test
flutter build apk --release --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
```

The APK and exact build metadata are kept in [releases](releases/README.md). Check [backend verification notes](../Backend/docs/verification.md) for what was actually tested and what still depends on external configuration.

The original `Docs/`, `Design/`, `Assets/` and `Backup/` are read-only source references. Requirements deliberately excluded from the initial product scope remain excluded: student boarding/attendance/QR, payments, public signup and dedicated GPS hardware are not added by the backend integration.
