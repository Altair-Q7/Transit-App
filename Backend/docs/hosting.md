# Portable hosting and recovery

The Flutter and React apps connect to a configurable HTTPS API origin. Frappe + ERPNext can run on a suitable VPS or managed Frappe environment. Hostinger requires a **VPS** for this Python stack. Its ordinary web hosting can serve a separately built static React frontend; the backend needs its own server processes.

Reference: [Hostinger supported runtimes](https://www.hostinger.com/support/which-programming-languages-and-frameworks-are-supported-at-hostinger/), [Hostinger Docker template](https://www.hostinger.com/support/8306612-how-to-use-the-docker-vps-template-at-hostinger/), [official Frappe Docker services](https://github.com/frappe/frappe_docker/blob/main/compose.yaml).

## What moves together

- Versioned Sarathy custom app and pinned Frappe/ERPNext image.
- MariaDB database volume: schools, accounts, trips, records and history.
- Frappe sites volume: private files, site configuration and encryption keys.
- Redis queues, worker, scheduler, websocket and HTTP gateway services.
- Public hostname, TLS and exact allowed React origins.

Changing a hosting provider does not require rewriting either UI. Keeping the same public API hostname lets DNS point to the new server. If the API hostname changes, update `VITE_API_BASE_URL` for the web build and `SARATHY_API_BASE_URL` for the Android build, then rebuild/release those clients.

## Build the server image

From the repository root:

```bash
docker build -f Backend/deploy/Dockerfile -t sarathy-backend:0.2.0 Backend
```

The image includes the custom app. Production has no bind mount of the application source. Use a private registry or transfer the image to the VPS. No env files or development virtual environments enter the build context.

## Prepare a VPS

Install Docker + Compose. Copy the `Backend/deploy` files and setup/configuration/backup scripts, or check out the repository privately. Generate new secrets for a new environment; retain the original site secrets when migrating existing data. Keep `.env.frappe` mode600 and outside Git. Include:

```dotenv
MARIADB_ROOT_PASSWORD=<random>
SARATHY_ADMIN_PASSWORD=<random>
SARATHY_TOKEN_SECRET=<at least 32 random characters>
SARATHY_DOMAIN=api.yourdomain.com
SARATHY_IMAGE=sarathy-backend:0.2.0
```

Use the production Compose file, not the local bind-mounted source configuration:

```bash
docker compose --env-file Backend/.env.frappe -f Backend/deploy/compose.production.yml up -d db redis-cache redis-queue backend
```

For a fresh site, copy/run the same bootstrap script against this project's backend container, supplying the secret env file. The native Administrator password is only used to create a fresh site:

```bash
docker cp Backend/scripts/bootstrap-site.py sarathy-production-backend-1:/tmp/bootstrap-sarathy.py
docker exec --env-file Backend/.env.frappe sarathy-production-backend-1 python /tmp/bootstrap-sarathy.py
```

Set the real API and frontend addresses before opening the service:

```bash
python Backend/scripts/configure-site.py --production --public-url https://api.yourdomain.com --web-origin https://app.yourdomain.com
python Backend/scripts/configure-site.py --production --geoapify
```

Configure an outgoing Frappe Email Account for real invitations and OTP delivery. Address search/bus road routing need a Geoapify key. OpenFreeMap street maps do not require one.

Point the domain DNS at the VPS and allow ports80/443. Start remaining services:

```bash
docker compose --env-file Backend/.env.frappe -f Backend/deploy/compose.production.yml up -d
```

Caddy terminates HTTPS and forwards to Frappe's gateway. MariaDB and Redis expose no host ports. The internal `sarathy.local` site name is independent of the public API hostname. Native ERPNext browser sign-in remains at the API origin's `/login`; Sarathy demo users use the custom mobile/web apps.

## Backups and restoration

```bash
python Backend/scripts/backup.py --production
```

The resulting private folder contains database SQL, public/private files and site configuration. Copy it off-server securely. Preserve site encryption keys and `sarathy_token_secret`; losing these breaks encrypted settings or existing sessions. Backup files contain secrets.

Restore into an isolated new site first. Use the native command against its backend:

```bash
bench --site sarathy.local restore /path/database.sql.gz --with-public-files /path/public-files.tar --with-private-files /path/private-files.tar
bench --site sarathy.local migrate
```

Actual backup filenames may differ; use the generated artifacts. Retain the destination database credentials while restoring the source encryption key and Sarathy secret from the backed-up site configuration. Verify users, document downloads, counts and a login before changing production DNS. Do not run a restore over an active site without a planned migration.

Routine container restarts and upgrades preserve named volumes. **Do not use `docker compose down --volumes` on a site whose data you want to retain.** St. Carlos is a persistent tenant, not a startup reset script. Raw location retention defaults to90days and is configurable; school/trip/audit records are not reset by that housekeeping task.

## Verification limits

On 5 December, the packaged production image passed fresh installation, immediate repeated bootstrap without a worker, isolated SQL/files/config restoration, restart persistence, matching private file hashes and real HTTP login/MFA/download checks. See [the connected verification record](verification.md) and `scripts/verify-recovery.py` (relative to `Backend/`) for evidence and reproduction. This drill found and corrected unchanged Module Profile saves that could fail under a native queued-update lock. St. Carlos and live volumes were preserved; only isolated QA projects were stopped.

The production image and Compose configuration can be checked locally. A successful local container build does not establish public DNS, TLS issuance, SMTP delivery or capacity at a hosting provider. No Hostinger/Render account has been provisioned or charged by these changes. Choose capacity from measured fleet/load requirements rather than treating a sleeping free service as a reliable live-tracking deployment.
