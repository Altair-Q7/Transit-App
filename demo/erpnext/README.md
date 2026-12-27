# Super Administrator — actual ERPNext Desk

This opens Sarathy's customised native ERPNext Desk. It runs on the real local
Frappe/ERPNext backend and uses the persistent St. Carlos demonstration database.

From the repository root:

```bash
python3 demo/erpnext/start.py
```

Or run `demo/erpnext/start.sh`. If the backend is already available, the launcher
opens the workspace immediately. If its previously installed containers are
stopped, the launcher resumes them while preserving their database/site volumes.
It does not recreate existing containers or run migration during a normal launch.

| Item | Value |
| --- | --- |
| Workspace | <http://127.0.0.1:8001/desk/sarathy-platform> |
| Demo email | `platform@sarathy.demo` |
| Demo password | `Sarathy@123` |
| Demo verification code | `246810` |

The school web account is `admin@stcarlos.demo`, with the same demonstration
password/code. Use the connected School Administrator desktop link on the main
demo landing page to share the ERPNext database. Its offline browser demo has a
separate local dataset.

## First installation on another computer

Install Python 3, Docker and Docker Compose. Then run:

```bash
python3 demo/erpnext/start.py --setup
```

The first setup downloads the pinned images and installs ERPNext and Sarathy; it
needs internet and can take several minutes. Setup follows the existing backend
procedure, retaining existing data when resuming a site. Private credentials stay
inside ignored `Backend/.env.frappe`; the launcher never prints them. Private
setup diagnostics stay in ignored `Backend/artifacts/demo-launcher/`, outside the
folder served by the demo landing page.

After setup, the local backend works while Docker and this computer are running.
The native ERPNext application requires these local services. The Android and
offline browser demonstrations are the standalone choices that work without the
backend. Actual street tiles, address search and road-routing providers require
their normal network/provider access.

## Useful checks

```bash
# Read-only availability check, suitable for the demo landing page.
python3 demo/erpnext/start.py --check

# Resume if necessary and print the URL without launching a browser.
python3 demo/erpnext/start.py --no-open
```

The launcher reuses a healthy server before doing any Docker work. It never
resets, restores or removes persistent school data. St. Carlos edits, trips,
documents and history survive closing/reopening the demo. Use the existing
[backend backup procedure](../../Backend/docs/hosting.md#backups-and-restoration)
for a recovery copy.
