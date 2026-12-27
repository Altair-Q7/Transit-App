# Application architecture

The full, editable [application blueprint](../../Frontend/docs/blueprint/Sarathy-Application-Blueprint.docx) records the complete architecture, six roles, 24 record types, trip/GPS workflows, build procedures and remaining implementation. It was authored before the 5 December continuation. Follow the [development checklist](../../Frontend/docs/development-checklist.md) for later verification results.

## Applications

- Flutter Android: School Administrator, Fleet Manager, Driver, Attendant and Parent.
- React/TypeScript: School Administrator portal; earlier platform view retained as reference.
- Native ERPNext Desk: selected Super Administrator interface at `/desk/sarathy-platform`, authored in `Frontend/erpnext-desk/src/`.

All clients share the custom Sarathy Frappe application alongside ERPNext. MariaDB stores school records; the Frappe sites volume retains private files, configuration and encryption keys. Redis, workers and the scheduler support background work. A gateway serves HTTP and assets; production adds Caddy for HTTPS. The retired FastAPI prototype is preserved in Git history and a verified external archive, outside the active source tree. See [repository maintenance](../../Frontend/docs/repository-maintenance.md).

## Request and authority flow

React and Flutter use the [dispatcher contract](api-contract.md). Login creates server-scoped sessions. Workspace reads return role-filtered snapshots; validated commands return the updated authoritative state. The backend rechecks school membership, verification, assignments and lifecycle constraints on every operation. Native platform data also requires application MFA after native password login.

Services under `frappe-bench-app/sarathy/sarathy/services/` separate responsibilities:

| Module | Responsibility |
| --- | --- |
| `identity.py` | Native users, passwords, MFA, invitations and rotating opaque sessions |
| `store.py`, `workspace.py` | School scope, eligibility, DTOs and role-specific snapshots |
| `commands.py` | Business transitions, allocation locks, idempotency and audit |
| `tracking.py` | Driver/device-bound sessions, validated telemetry and current position |
| `maps.py` | Themed map styles and optional Geoapify adapters |
| `platform_desk.py`, `native_boundary.py` | Native platform role/MFA and restrictions on generic framework APIs |
| `files.py` | Scope-checked private file bytes |
| `seed.py`, `jobs.py` | One-time permanent demo creation and retention cleanup |

MapLibre renders OpenStreetMap/OpenFreeMap streets. Optional Geoapify search and road routing require a private server key. ETA, proximity, geofencing and deviation alerts remain separate implementation work; a key does not complete them.

## Persistence and development boundaries

St. Carlos is a permanent fictional tenant. Restarting, migrating or reseeding must retain existing school records and user changes. Automated suites use disposable UUID tenants. Backups must include SQL, both file archives and the site configuration. See [hosting and recovery](hosting.md).

Author frontend changes only in `Frontend/`. Synchronise native Desk assets with `Backend/scripts/sync-desk-assets.py`; packaged copies in the Frappe app are generated deployment assets. Preserve the original `Docs/`, `Design/`, `Assets/` and `Backup/` references.

## Readiness

This is a connected local testing application. Remaining work includes complete non-demo staff binary uploads, persisted vehicle photos, multi-membership login selection, tracking intelligence and deployment-specific verification. See [verification](verification.md) for dated evidence and limits. Do not infer public deployment or production readiness from a local build.
