# Sarathy backend: Frappe + ERPNext

Sarathy is a custom Frappe application installed alongside ERPNext. Flutter and React use its scoped API. The native ERPNext browser interface is also available to an authorised internal administrator.

The [application blueprint](../Frontend/docs/blueprint/Sarathy-Application-Blueprint.docx) explains the complete architecture, roles, record model and build/completion procedures. The selected Super Administrator interface is the custom native ERPNext Desk workspace; the School Administrator continues to use React and Flutter.

The permanent **St. Carlos Higher Secondary School** is an isolated fictional demo tenant stored in MariaDB. Seeding happens once. Starting, migrating or restarting the server does not reset users, passwords, vehicles, trips, documents or history.

## Start locally

Install Docker with Compose, then run from the repository root:

```bash
python Backend/scripts/setup-local.py
```

The first installation takes several minutes. Subsequent runs preserve the database and site volumes. The existing separate `erpnext-*` Docker project is not modified.

- Custom Super Administrator Desk: `http://127.0.0.1:8001/desk/sarathy-platform`
- API and ERPNext browser interface: `http://127.0.0.1:8001`
- React: `cd Frontend/web && npm ci && npm run dev`
- Flutter: `flutter run --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001`
- USB Android testing: `adb reverse tcp:8001 tcp:8001`

Demo accounts use password **`Sarathy@123`**. Administrative demo verification code: **`246810`**. Those fixed codes work only for explicitly marked demo accounts in a demo school.

| Role | Contact |
| --- | --- |
| Platform Super Administrator (ERPNext Desk) | `platform@sarathy.demo` |
| School Administrator (web/mobile) | `admin@stcarlos.demo` |
| Fleet Manager | `fleet@stcarlos.demo` |
| Driver | `ramesh@stcarlos.demo` |
| Attendant | `anitha@stcarlos.demo` |

The other existing fixture accounts remain available. Native ERPNext `Administrator` uses the separately generated password in ignored `.env.frappe`; demo school accounts do not receive ERPNext Desk administration rights.

## Code map

| Folder | Purpose |
| --- | --- |
| `frappe-bench-app/sarathy/sarathy/api.py` | Stable API transport and scoped private file access |
| `frappe-bench-app/sarathy/sarathy/services/` | Identity, school workflows, read models, GPS, maps and scheduled cleanup |
| `frappe-bench-app/sarathy/sarathy/sarathy/doctype/` | Reviewable Frappe record schemas and controllers |
| `deploy/` | Pinned server image, local Compose, production Compose and HTTPS gateway |
| `scripts/` | Setup, private configuration, QA and backups |
| `tests/` | Real Frappe/MariaDB tests using disposable UUID tenants |
| `docs/` | API, architecture, hosting and verification notes |
| Git history and verified external archive | Retired FastAPI prototype preserved outside the active app tree |

The source schemas are shipped as DocType JSON. `scripts/generate-doctypes.py` is a development helper; edit/review the shipped schemas deliberately before migrating an existing database.

## API example

Both frontends call `POST /api/method/sarathy.api.dispatch`:

```json
{"path":"/workspace","method":"GET","body":{}}
```

Authenticated requests carry `Authorization: Bearer <access-token>`. Frappe wraps successful values in `message`. Public login, verification, refresh, invitation and recovery requests omit the bearer header. Role and school are derived from the server membership, never from a selected UI role. See [the API contract](docs/api-contract.md).

## Maps and configuration

MapLibre renders real OpenStreetMap vector data through OpenFreeMap, with Sarathy day/night styles and visible attribution. The fictional stop coordinates are editable. A line connecting stops is labelled accordingly; it is not presented as a calculated road route.

Geoapify provides optional address search and bus road routing. Configure its key privately:

```bash
python Backend/scripts/configure-site.py --geoapify
```

The command prompts without echoing the key. Until configured, address search/routing return a clear unavailable response; street maps continue to work. SMTP for real account verification is configured through an outgoing Frappe Email Account. Demo verification needs no external mail service.

## Verify and back up

```bash
python Backend/scripts/test-backend.py
python Backend/scripts/backup.py
```

Backups include native SQL, private/public files and site configuration. They contain credentials and must remain private. Keep a separate off-server backup. See [hosting and restore](docs/hosting.md) and [verified scope and remaining work](docs/verification.md).
