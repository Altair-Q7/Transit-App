# Sarathy API

FastAPI provides guest transit information and authenticated crew/operator workflows. PostgreSQL stores fleet and GPS history on Render; Redis is a disposable live cache and shared rate limiter. Local development can use SQLite and an explicit one-process memory adapter.

See [the project setup guide](../docs/getting-started.md) and [deployment notes](../docs/deployment.md).

## Local development

Use Python 3.12 and an activated virtual environment:

```bash
pip install -r requirements-dev.txt
cp .env.example .env
alembic upgrade head
# In .env, set ENABLE_DEMO_ACCOUNTS=true and a DEMO_ACCOUNT_PASSWORD
# of at least 12 characters, then seed a fresh database:
python -m app.cli.seed_demo
uvicorn app.main:app --reload
```

Interactive API reference: <http://localhost:8000/docs>.

## Render testing deployment

The repository's Render Blueprint creates PostgreSQL, Redis-compatible Key Value and this API. The startup script `ops/render-start.sh` applies migrations, conditionally seeds the explicitly enabled demo fleet, and starts one Uvicorn worker on Render's injected `PORT`.

Hosted demo settings are `ENV=demo`, `STORAGE_BACKEND=redis`, `AUTO_CREATE_TABLES=false`, a generated `SECRET_KEY`, PostgreSQL `DATABASE_URL`, Redis `REDIS_URL`, `ENABLE_DEMO_ACCOUNTS=true`, and a private `DEMO_ACCOUNT_PASSWORD` of at least 12 characters. Render's `postgres://` URL is normalized to the psycopg driver automatically.

Demo seeding creates one operator (`operator@demo.sarathy.app`), two crew accounts (`9999000001`, `9999000002`), two buses and two labelled sample routes. It never creates running trips or artificial GPS. Repeated runs preserve existing passwords and data; password replacement requires the explicit `--reset-passwords` flag. An existing phone owned by another fleet is never silently reassigned.

`/health` is liveness; `/readyz` checks both the database and cache and returns 503 while either is unavailable. Use `/readyz` for the Render health check. Free-host cold starts, database expiry and provider limitations are described in the deployment guide.

## API additions

- `GET /api/v1/public/config`: demo label and available place/walking capabilities.
- `GET /api/v1/public/journeys`: direct, forward-direction services between two selected stops, with boarding-stop arrivals.
- `GET /api/v1/admin/fleet`: operator buses, routes, crew and active trips.
- `PATCH /api/v1/buses/{id}`: bus details and service availability.
- `PUT /api/v1/routes/{id}`: ordered stop/shape editing; active trips prevent editing. Existing physical stop IDs are preserved.
- `PATCH /api/v1/crew/{id}`: staff details and password changes.

All public passenger reads remain anonymous. Each staff mutation resolves the current account and checks operator/trip ownership. GPS retains the original capture time and stable event ID; duplicate, stale and out-of-order events cannot revive a completed trip or make an old location appear fresh. The latest-position index supports efficient history reads. PostgreSQL also enforces a unique active trip per bus and crew.

## Tests

```bash
python -m pytest -q
```

Tests use isolated SQLite and memory storage. The Render preparation was additionally exercised against isolated real PostgreSQL 17 and Redis containers, including migrations, all three logins, trips, GPS, arrivals, incident verification and health recovery. New passwords use Argon2; legacy bcrypt passwords remain verifiable. JWT sessions use PyJWT.
