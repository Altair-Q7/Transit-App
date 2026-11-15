# Run Sarathy locally

## 1. Tools

- Flutter 3.44 or later, with Dart 3.12 or later.
- Docker and Docker Compose for the simplest backend setup.
- JDK 21 and Android SDK 36 for Android builds. MapLibre 0.28 requires Android 7 / API 24 or later.
- iOS builds require macOS, Xcode, and iOS 15.5 or later; they cannot be built on Linux.

You can start with the browser and learn the rest later.

## 2. Start the backend

Run from the repository root:

```bash
docker compose up --build -d
docker compose logs -f backend
```

Startup applies migrations and adds the three-account sample fleet. API documentation: <http://localhost:8000/docs>. Liveness: <http://localhost:8000/health>. Database/cache readiness: <http://localhost:8000/readyz>.

Docker saves the database in the `demo_testing_data` volume. Earlier learning data is kept in its previous volume. `docker compose down` stops the API and keeps data. Avoid `down -v` unless you intend to delete the current demo database.

## 3. Start Flutter

In a second terminal, from the repository root:

```bash
cd sarathy_app
flutter pub get
flutter run -d chrome --web-port 8787
```

Passenger browsing is open immediately. The map uses OpenFreeMap's OSM-based tiles without a key. Geoapify address search/walking are optional; see [Maps](maps.md).

Open **More → Crew sign in** with phone `9999000001` or `9999000002`, password `SarathyDemo2026!`. The operator email is `operator@demo.sarathy.app` with the same initial local password. Demo shortcuts fill account identifiers; the password is entered separately. Render uses a generated password instead. See [Demo testing](demo-testing.md).

## 4. Try the whole flow

1. Browse a sample route and open a stop. Save it and check the Saved tab. In Plan trip, try Aluva Metro → Edappally.
2. Sign in as crew, select `DEMO-01` and `Demo · Aluva → Edappally`, and start a trip.
3. Allow location access. A real device near the sample route gives meaningful arrival estimates; GPS far from the route correctly produces no arrival estimate.
4. In another browser window, see the active bus and its most recent position.
5. Submit a crew incident. Sign in as operator in another window, verify it, and see it in passenger Alerts.
6. Start work and resolve the report. The public alert disappears after resolution.
7. Complete the trip. Sharing stops and the trip leaves the active-bus list.

## Android emulator

The Android default API address is `http://10.0.2.2:8000/api/v1`, which reaches the host from an emulator:

```bash
cd sarathy_app
flutter run -d YOUR_EMULATOR_ID
```

The map plugin requires **JDK 21**, even if an older counter app compiled with JDK 17. Set `JAVA_HOME` to your JDK 21 installation before running Flutter, or configure the Flutter JDK path using your local SDK setup.

## Android phone over USB

Forward the API port so the phone can reach your computer:

```bash
adb reverse tcp:8000 tcp:8000
cd sarathy_app
flutter run -d YOUR_DEVICE_ID --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

Development HTTP is allowed only in debug/profile Android builds. Release builds should use an HTTPS API.

## Optional local configuration file

```bash
cd sarathy_app
cp config.example.json config.local.json
flutter run -d chrome --web-port 8787 --dart-define-from-file=config.local.json
```

Edit `API_BASE_URL` for your device. `config.local.json` is ignored by Git. A map key in a Flutter build is public; use a restricted tile key. Keep the server Geoapify key in backend configuration.

## Python without Docker

Use **Python 3.12** for the currently pinned backend dependencies:

```bash
cd backend
python3.12 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env
# In backend/.env, set ENABLE_DEMO_ACCOUNTS=true and choose
# DEMO_ACCOUNT_PASSWORD with at least 12 characters before seeding.
alembic upgrade head
python -m app.cli.seed_demo
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Development uses SQLite and an explicit memory cache with one API process. Hosted demo environments require PostgreSQL/MariaDB and Redis. Use [Render](render.md) for the free test deployment or [Deployment](deployment.md) for the MariaDB reference.

## Troubleshooting

| Symptom | First thing to check |
|---|---|
| Unable to connect | API `/health`, correct `API_BASE_URL`, and Docker logs |
| Browser CORS error | Use port 8787 or add the actual app origin to backend `CORS_ORIGINS` |
| No active buses | Sign in as crew and start a trip; sample seeding does not invent active buses |
| Arrival unavailable | GPS may be stale, missing, off the route, or the bus has passed this stop |
| Place search unavailable | Configure the backend Geoapify key and recreate/restart the API |
| Location permission denied | Search manually as passenger; enable permission before crew sharing |
| Java target 21 error | Android MapLibre builds require JDK 21 |

After moving this repository, reopen your editor at the repository root or `sarathy_app`; the earlier `app/sarathy_app` path no longer exists.
