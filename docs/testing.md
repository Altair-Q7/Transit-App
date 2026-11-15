# Testing

Run these checks after a meaningful change. Use the feature-specific test while working; run the full set before committing.

## Flutter checks

```bash
cd sarathy_app
flutter analyze
flutter test
flutter build web
# Also verify GPS coordination compiled to JavaScript:
flutter test --platform chrome test/data/trip_lifecycle_test.dart
```

Android, with JDK 21 configured:

```bash
flutter build apk --debug
```

Tests cover API request formats and errors, session boundaries, cached public data, demo capabilities, direct journeys, fleet state, persisted favourites/theme, stale GPS, durable queue retry/deduplication, GPS recovery and cancellation, guest access, failed sign-in, and narrow layouts with large text. Map rendering is checked in a real browser/device; widget tests use the list-based desktop fallback.

## Backend checks

Docker keeps the supported Python version separate from your system Python:

```bash
# From the repository root
docker build --target test -t sarathy-test backend
docker run --rm sarathy-test
```

Or, inside an activated Python 3.12 virtual environment:

```bash
cd backend
pip install -r requirements-dev.txt
python -m pytest -q
```

Each API test gets its own SQLite database and a fresh memory cache. The tests do not use a running development or production database. They cover crew/operator tenant boundaries, login/provisioning, fleet edits, direct journeys, configuration validation, readiness, demo seeding, trip lifecycle, invalid/future GPS, stale arrivals, deduplication, out-of-order updates, passed stops, and incident verification/resolution.

SQLite tests do not establish PostgreSQL behavior. For a hosting change, also run migrations and the main API flow against an isolated PostgreSQL/Redis deployment with the same `ENV=demo` settings as Render. Confirm all three demo logins, GPS/arrivals, duplicate handling, a second crew trip, incident verification, and `/readyz` behavior when Redis is unavailable. Keep this separate from any existing development database.

## Manual end-to-end test

Follow [Demo testing](demo-testing.md) for the three-account passenger/crew/operator flow. Verify these edge cases too:

- Deny passenger location: manual stop search remains available.
- Search for a nonexistent stop: show an empty result, not unrelated demo stops.
- Disconnect while crew sharing is active: pending count increases and previously captured times survive retry.
- Wait over 30 seconds without new GPS: passenger tracking shows delayed updates and no fresh ETA.
- End a trip: sharing stops, its pending points are cleared, and public active trips update.
- Sign out: return to passenger browsing, with no continuing crew location subscription.
- Expire the staff token during a request: return to sign-in without applying a late result to another session.
- Restart while offline: cached stop/route information can appear, but old bus positions must not appear as fresh.
- Search direct journeys in reverse order: return only services that actually serve that direction.
- Edit a route used by a running trip or deactivate its bus: reject the conflicting change.
- Use 2× text size: forms, long route names, and actions remain reachable.
- Verify an incident as another operator: it must fail with 404.

Use controlled test GPS or a route near your actual device. Sample Aluva locations do not make a distant device's location a valid bus route observation.

## Results and limits

See [Readiness](readiness.md) for what was run during consolidation and what still needs field testing. A passing build establishes that code compiles; a fleet-device pilot establishes location and network behavior under real operating conditions.
