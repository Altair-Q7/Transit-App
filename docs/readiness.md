# App readiness

Testing-release update: **15 November 2026**. The original consolidation was validated on 4 November; the UI, fleet controls and hosted demo configuration have since expanded.

## Implemented

- One Flutter app replaces the counter project and disconnected demo. The repo has `sarathy_app`, `backend`, and `docs` as its three visible directories.
- Demo branding and launcher artwork are retained in feature folders. The updated UI uses Explore, Plan trip, Saved and More navigation, light/dark themes and shared components.
- Guest passenger map/list, nearby stops, stop/route filtering, direct journeys, saved stops, stop arrivals, route details, selected-bus tracking and verified service alerts use backend data. Cached public stop/route information remains available during outages without presenting old trips as live.
- Staff authentication, crew fleet selection, trip start/end, location sharing, original GPS capture times, durable bounded upload queues, duplicate handling, and incident reporting are connected.
- Operator reports can be verified, moved into work, and resolved; resolving removes the public alert. Fleet APIs and forms support buses, ordered routes/stops and crew accounts. Active-trip constraints protect conflicting bus/route edits.
- Trip/fleet ownership, GPS bounds, stale data, out-of-order points, passed stops, and trip completion are enforced in the API.
- Versioned Alembic migrations, Docker startup scripts, local three-account demo, PostgreSQL/Redis Render Blueprint, MariaDB/Redis production reference and backup script are included.
- Demo seeding is explicit, idempotent and restricted to development/demo environments. It creates one operator, two crew members, two buses and two labelled sample routes, with no automatic trips/GPS. A separate manual playback tool supports controlled passenger testing.
- Hosted configuration refuses SQLite, memory cache, automatic table creation and weak signing secrets. `/readyz` checks database/cache connectivity. New passwords use Argon2; older bcrypt hashes remain verifiable.

## Validation record

The following checks were completed on 15 November 2026 for the testing release.

| Current check | Last confirmed result |
|---|---|
| Backend API/configuration/regression suite | 28 passed |
| Render YAML | Published JSON schema and authenticated Render Blueprint validation passed |
| Flutter analysis/unit/widget checks | No analysis issues; 34 tests passed |
| Web and Android debug builds | Both passed; Android uses the hosted HTTPS API |
| Browser flow with controlled GPS | Search, favourites, direct journeys, live arrivals, crew start/upload/report/pause/resume/end, operator verification/work/resolution passed with no page errors |
| Android 16 device startup | Updated app installed and opened on A142; hosted stops and native MapLibre map rendered |
| Real PostgreSQL 17 / Redis 8.6 | 30 HTTP checks passed, including migrations, repeatable seeding, GPS after restart/cache loss, outage recovery and fleet/incident operations |
| Public Render deployment | Live at https://sarathy-demo-api.onrender.com; 42 HTTPS checks passed, including all three logins, GPS/deduplication, passenger ETA/journeys, incidents and completion |
| GitHub Actions | Flutter, backend and Render schema jobs passed on the published testing branch |

The initial hosted deployment runs commit `b3b0320b1403a57e89fdcfada13847209d49d29f`.
Later documentation/cache-ignore changes do not alter that API runtime. Resources
are all free in Singapore. The PostgreSQL database expires on **15 December 2026
at 15:31 UTC**. Hosted verification completed its labelled test trip and resolved
its incident. No trips or public alerts remain active; test history is retained.

The explicit Android demo build may embed only the disposable demo-fleet password
to prefill the three account shortcuts. Treat that password as available to anyone
holding the demo APK. Server signing keys and database credentials are never
included. Normal Flutter builds leave `DEMO_PASSWORD` empty.

The following results belong to the **4 November consolidation baseline**. They provide useful history but should not be treated as reruns of the current UI.

| Check | Result |
|---|---|
| Flutter static analysis | No issues |
| Flutter unit/widget tests | 13 passed |
| Crew lifecycle tests compiled for Chrome | 4 passed |
| Backend API/regression tests | 14 passed |
| Flutter web build | Passed |
| Android debug build | Passed with JDK 21 |
| Android device startup | Installed and opened on the connected A142, Android 16; native map and stop list displayed |
| Browser journey with controlled GPS | Crew login/start/upload, passenger tracking, reporting, completion/logout, operator verification/work/resolution passed; no page errors |
| Actual MariaDB + Redis | Migrations, signup/login, fleet creation, crew provisioning, trip/GPS, ETA, incident verification, and completion passed in an isolated deployment |
| Database backup | The isolated MariaDB deployment produced a completed compressed dump |

Browser checks use controlled test GPS; they do not establish road or battery behavior. Automated location tests explicitly check that completion and sign-out cancel the location subscription, and that temporary location errors can recover. Tests exposed and corrected a JavaScript-only event-ID integer issue.

## Configuration still needed

Geoapify tile integration is implemented, with OpenFreeMap as the default key-free OSM provider. Authenticated Geoapify address/walking requests require your own server key and were not exercised against a paid/account-backed service. Missing-key behavior is tested. See [Maps](maps.md).

Sample route geometry and stop coordinates are labelled and need operator verification. Startup never creates running buses, GPS or fixed demo ETAs. The optional playback command sends explicitly simulated positions only when a tester runs it against the demo fleet. GPS outside the route produces an unavailable estimate.

## Before a public pilot

- Verify real routes/stops and the direction of travel with the first operator.
- Field-test Android/iOS screen-lock behavior, permission changes, weak signal, offline upload recovery, battery usage, and actual arrival accuracy. Android startup was checked; sustained device GPS was not.
- Build/test iOS on macOS. Desktop map rendering is not supported by the selected MapLibre plugin.
- Add real schedules/GTFS and transfer planning if the pilot needs them. Current arrivals are approximate route-distance estimates, with a fallback speed, rather than schedule or traffic predictions.
- Add Malayalam/localisation and any pilot-specific accessibility refinements. The current UI is English.
- Establish location-history retention, monitoring, backup restore testing, dependency updates, release signing, and app-store configuration.
- Confirm Render's trusted proxy IP/CIDR configuration before increasing public traffic; the current service keeps conservative forwarded-header trust.

Passenger data currently refreshes every five seconds. Crew can choose a bus/route within their operator's fleet; a vehicle-specific duty roster is future work. The optional legacy WebSocket endpoint remains process-local; the Flutter app uses database-backed HTTP reads.
