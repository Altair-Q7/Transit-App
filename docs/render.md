# Free Render testing backend

The root [`render.yaml`](../render.yaml) describes the testing environment. It must be deployed to an authenticated Render account before the app has a public backend URL. The configuration alone does not publish anything.

## Current deployment

The testing API is live at **https://sarathy-demo-api.onrender.com**. Its
[/readyz](https://sarathy-demo-api.onrender.com/readyz), all three demo logins and
the complete trip/GPS/passenger/incident flow passed 42 HTTPS checks on
15 November 2026. The test trip is complete and its incident resolved. Source branch:
[`feat/passenger-demo-render`](https://github.com/Altair-Q7/Transit-App/tree/feat/passenger-demo-render).

These three resources were created through the authenticated Render CLI/API using
the Blueprint settings. They are separate from existing projects and all use
the free plan in Singapore. They are not attached to a Blueprint sync. Avoid
creating a duplicate Blueprint while using the existing free database/cache.

- [API service](https://dashboard.render.com/web/srv-dbst236c6qcc73a3i0dg)
- PostgreSQL: `dpg-dbst0oe7bikc73cdgkp0-a`, expires **15 December 2026, 15:31 UTC**
- Key Value: `red-dbst0rm7bikc73cdgt90`

The generated demo password is available in the API's Environment settings. This
local workspace also has an ignored, permission-restricted `.env.demo.render`
containing only that password and the app API URL. Do not commit it.

## What the Blueprint creates

| Resource | Purpose | Selected plan |
|---|---|---|
| `sarathy-demo-api` | Dockerized FastAPI API | Free web service |
| `sarathy-demo-db` | PostgreSQL 17: accounts, fleet, trips and GPS history | Free Postgres |
| `sarathy-demo-cache` | Redis-compatible Key Value: transient cache and rate limits | Free Key Value |

All three use the Singapore region. Database/cache connections use Render's internal addresses; the Blueprint does not allow external database/cache connections. There is no paid disk, background worker or pre-deploy job. The API applies migrations and the explicitly enabled demo seed in its startup script, then listens on Render's `PORT`.

PostgreSQL is the source of truth for the latest bus position. Restarting the cache cannot turn an older cached point into a new observation. `/readyz` checks both database and cache connectivity; `/health` only confirms the API process is responding.

## Recreate from the dashboard

1. Commit the reviewed app/backend changes and `render.yaml` to the intended branch of your Git repository. Use a private repository if the included product documents should remain private.
2. Sign in to [Render](https://dashboard.render.com/). Choose **New → Blueprint**, connect your Git provider and select that repository and branch. Leave the Blueprint path as `render.yaml`.
3. Review the three resources. Each must show the **Free** plan. If that workspace already has a free database or Key Value instance, resolve the resource conflict before continuing.
4. Deploy the Blueprint. In the API logs, expect Alembic migrations followed by `Demo fleet ready`. Passwords are not printed.
5. Copy the actual API URL from the web service, for example `https://YOUR-SERVICE.onrender.com`. Service names can receive suffixes, so use the dashboard URL.
6. Open `https://YOUR-SERVICE.onrender.com/readyz`, then `/docs` and `/api/v1/public/config`. The configuration response should show `demo_mode: true` without exposing credentials.
7. In the API service's **Environment** settings, retrieve the generated `DEMO_ACCOUNT_PASSWORD` and share it only with your testers. The accounts are listed in [Demo testing](demo-testing.md).

Render's [Blueprint setup guide](https://render.com/docs/infrastructure-as-code) describes the repository connection and deployment flow. The [Blueprint reference](https://render.com/docs/blueprint-spec) explains individual YAML settings.

## Connect Flutter

For a local browser app using the hosted API:

```bash
cd sarathy_app
flutter run -d chrome --web-port 8787 \
  --dart-define=API_BASE_URL=https://YOUR-SERVICE.onrender.com/api/v1
```

For an Android test build, with JDK 21 configured:

```bash
cd sarathy_app
flutter build apk --debug \
  --dart-define=API_BASE_URL=https://YOUR-SERVICE.onrender.com/api/v1
```

Enter the generated password in the app. It does not need to be embedded in a build. The backend advertises demo mode, which enables the three account shortcuts in **More**.

`CORS_ORIGINS` already permits the local browser on port 8787. When hosting Flutter web elsewhere, add its exact HTTPS origin to that comma-separated setting and redeploy the API. Native Android/iOS requests do not use browser CORS.

Optional Geoapify place search/walking uses `GEOAPIFY_API_KEY` in the API's Render environment. Optional Geoapify map tiles use the separate Flutter `GEOAPIFY_MAP_KEY` build value. The default OpenFreeMap map needs neither. See [Maps](maps.md).

## Secrets and future deploys

The Blueprint generates `SECRET_KEY`, `OPERATOR_SIGNUP_CODE` and `DEMO_ACCOUNT_PASSWORD`. Database/cache URLs are wired from their services. Keep these server values out of Flutter configuration and Git. `DEMO_PASSWORD` is an optional public demo-build convenience; anything placed there can be extracted from the app.

The seed is idempotent: it adds missing sample records and preserves existing passwords. Changing `DEMO_ACCOUNT_PASSWORD` after the first seed does not silently change existing accounts. See [Demo testing](demo-testing.md) before resetting accounts.

Automatic source deploys are disabled by `autoDeployTrigger: "off"`. After testing a source change, use the API service's **Manual Deploy** action for the reviewed commit. Blueprint configuration changes have their own sync behavior; review the resource diff before applying them.

The [official Render CLI](https://render.com/docs/cli) supports browser authentication with `render login` and Blueprint validation with `render blueprints validate render.yaml`. The Render and GitHub app connectors are disabled by workspace administration in this coding environment; authenticated CLI access was used for the deployment above.

## Free-plan boundaries

Render sleeps an idle free web service after 15 minutes; the next request can take about a minute. Local service files are ephemeral, which is why this deployment uses PostgreSQL. The free database expires after 30 days, has 1 GB of storage and no managed backups. Each workspace permits one free Postgres and one free Key Value instance. Key Value loses its contents on restart. Free services have usage quotas and are intended for testing. Check the current [free-plan documentation](https://render.com/docs/free) before deployment.

Keep a testing end date and export anything worth retaining before database expiry. A new empty demo database can be reseeded, but this does not recover trip history or operator edits. Long-term hosting needs an explicit persistence, backup and budget decision; this Blueprint requests only the temporary free resources above.
