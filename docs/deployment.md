# Deployment notes

For the requested free testing deployment, follow [Render](render.md). The root `render.yaml` uses PostgreSQL and Redis-compatible Key Value and explicitly enables the three-account demo. The root Compose file is the local equivalent with SQLite and a one-process memory cache. Deploy the API separately from the Flutter app and use HTTPS.

The remainder of this document covers the separate production reference and app release tasks. Demo hosting and production deployment have different data and account requirements.

`backend/compose.production.yml` is a reference for MariaDB, Redis, the API, and daily database backups. It applies Alembic migrations and never seeds sample accounts. Set the required environment variables through your deployment's secret configuration:

```dotenv
MARIADB_ROOT_PASSWORD=choose-a-long-random-root-password
MARIADB_PASSWORD=choose-a-long-random-app-password
DATABASE_URL=mysql+pymysql://sarathy:URL_ENCODED_APP_PASSWORD@mariadb:3306/sarathy
SECRET_KEY=generate-with-openssl-rand-hex-32
CORS_ORIGINS=https://your-app-origin.example
GEOAPIFY_API_KEY=optional-server-key
```

Passwords containing URL-reserved characters must be URL-encoded in `DATABASE_URL`. Do not commit real values. Start the reference from the repository root with your environment configured:

```bash
docker compose -f backend/compose.production.yml up --build -d
```

The API binds to localhost port 8000 for an HTTPS reverse proxy. Database and Redis have no published ports. Set `API_PORT` if the host port needs to differ. Memory storage and automatic table creation are refused in production; a production JWT secret must be at least 32 characters.

Set a private `OPERATOR_SIGNUP_CODE` to permit invited operator signup in a hosted environment; signup is otherwise disabled. Provision the operator through `/api/v1/auth/operator/signup` with that invite, then manage buses, routes and crews in the operator app or authenticated API endpoints in `/docs`. Disable demo seeding for production. Verify route geometry and stop locations before public operation. Crew currently selects from its own operator's fleet; per-vehicle roster scheduling is future work.

## Database changes

An initial Alembic migration creates the schema. For future changes:

```bash
cd backend
alembic revision --autogenerate -m "describe the schema change"
# Review the generated migration carefully.
alembic upgrade head
```

Run migrations against a fresh database or a database managed by this migration history. If you have older experimental tables, back them up and plan a schema/data migration; do not stamp an unknown database blindly.

## Android release signing

The checked-in project supports development builds. Use your own upload keystore and `sarathy_app/android/key.properties` for releases. The example properties file describes the fields. Keystores and actual signing properties are ignored by Git. Choose the final application ID before publishing to an app store.

Configure the Flutter API address to your HTTPS endpoint and restrict public tile keys. Validate permission prompts, privacy text, background location behavior, and store requirements on the exact release build.

## Operations

The passenger app polls HTTP every five seconds. Database-backed positions work across API workers. The older optional WebSocket manager is process-local; do not depend on it for cross-worker push delivery until Redis subscriptions are implemented.

The backup script detects dump failures before compression and writes complete files atomically. Backups are in a named volume; copy them off the host and test restoring them. Add uptime/error monitoring, a GPS history retention policy, and real fleet-device testing before public rollout.
