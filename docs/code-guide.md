# A guided tour of the code

Start with one small task, follow the path below, and run the corresponding tests. You do not need to understand the entire repository to change one screen.

## Flutter

```text
sarathy_app/lib/
├── main.dart                    Starts Flutter and loads preferences
├── app.dart                     Applies the theme and opens the passenger app
├── core/config.dart             API and map configuration
├── data/
│   ├── models.dart              Typed stops, journeys, fleet, trips and GPS data
│   ├── api_client.dart          HTTP requests and readable API errors
│   ├── app_controller.dart      Shared app state and trip/GPS coordination
│   ├── location_service.dart    Device location permissions and updates
│   └── preferences.dart         Saved stops, theme, public cache and pending GPS
├── features/
│   ├── passenger/               Explore, Plan trip, Saved, More and tracking
│   ├── crew/                    Crew trip controls and incident reporting
│   ├── operator/                Fleet overview, forms and incident workflow
│   ├── auth/                    Real staff sign in
│   ├── settings/                Appearance and location explanations
│   └── map/                     Shared MapLibre map implementation
└── shared/
    ├── app_scope.dart           Makes AppController available to screens
    ├── theme/                   Colours, typography and component styling
    └── widgets/                 Branding, buttons, errors and empty states
```

A **widget** describes what appears on screen. A **model** describes data. The **API client** sends requests. The **controller** coordinates the pieces and tells widgets when data changes. Related screens and their form widgets live together in a feature folder; shared branding and general-purpose controls live under `shared`.

For example, saving a stop follows this path:

```text
StopScreen button
  → AppController.toggleSaved(stop.id)
  → AppPreferences.saveStops(...)
  → notifyListeners()
  → Saved tab rebuilds
```

A crew GPS update follows this path:

```text
LocationService stream
  → AppController records the original GPS capture time and an event ID
  → AppPreferences stores the pending update
  → ApiClient posts it to /trips/ping
  → backend checks crew ownership and saves it
  → pending update is removed after acknowledgement
  → passenger polling reads the latest database position
```

Tokens and passwords are not saved in preferences. A staff user signs in again after restarting the app. Pending GPS is durable, bounded, and replayed only for the signed-in crew's active trip. Completing a trip removes its remaining queue.

The controller groups related work into passenger reads, staff authentication, crew trips/GPS and operator mutations. When learning it, start at the method called by your screen rather than reading the whole file. Session/capture counters reject work that finishes after sign-out or trip changes. Queue writes and uploads are serialized so two asynchronous operations cannot overwrite each other's pending points.

Cached stop/route information can still help during an outage. Cached data is scoped to the API address, and live trips are not restored as fresh bus positions. `api_client.dart` may retry a safe read while the free server wakes up; it does not automatically repeat a mutation whose server result is uncertain.

## Backend

```text
backend/
├── app/main.py                  Creates the FastAPI application
├── app/api/deps.py              Checks current staff identity
├── app/api/v1/endpoints/        HTTP endpoints grouped by feature
├── app/schemas/schemas.py       Validates incoming requests
├── app/models/                  SQLAlchemy database tables
├── app/services/transit.py      Passenger response views and route projection
├── app/services/redis_client.py Redis / local memory cache boundary
├── app/core/                    Settings, password/JWT security and rate limits
├── app/db/                      Database sessions
├── app/cli/seed_demo.py          Explicit three-account testing fleet
├── alembic/versions/            Versioned database schema migrations
├── tests/                       API and regression tests
└── ops/                         Startup scripts, demo playback and backups
```

A **request schema** checks whether input is valid. A **database model** describes how data is stored. An **endpoint** handles a request. A **migration** records a database structure change so another machine can reproduce it.

## Where common changes belong

| Change | Start here |
|---|---|
| Change colours or card styling | `sarathy_app/lib/shared/theme/app_theme.dart` |
| Change passenger home layout | `sarathy_app/lib/features/passenger/screens/explore_screen.dart` |
| Change navigation tabs | `sarathy_app/lib/features/passenger/screens/passenger_shell.dart` |
| Change direct journey results | `journey_screen.dart` → controller `findJourneys` → backend `public.py` |
| Change a bus/route/crew management form | `sarathy_app/lib/features/operator/` |
| Add a trip detail field | Backend view → Flutter model → screen |
| Change the API address | Build configuration, not every screen |
| Change a validation rule | `backend/app/schemas/schemas.py` and its API test |
| Add a database column | Model plus a new Alembic migration |
| Add a new screen | The relevant feature's `screens/` folder |
| Change the free hosted environment | Root `render.yaml` and `backend/ops/render-start.sh` |

Keep network calls out of layout widgets. Keep screen colours out of database code. Prefer a small function with a clear name before introducing a new framework or abstraction.

## Follow a journey search

```text
JourneyScreen: choose From and To
  → AppController.findJourneys(fromId, toId)
  → ApiClient GET public/journeys
  → backend checks forward ordered stops on direct routes
  → JourneyOption models
  → route options and available boarding-stop arrivals
```

This uses the fleet's stop/route data. The map provider draws the background; it does not supply bus routes, crew locations or schedules.

## Understand the runtime settings

| Setting location | Examples | Loaded when |
|---|---|---|
| Flutter build values | `API_BASE_URL`, `MAP_STYLE_URL`, optional public tile key | App build/start |
| Backend environment | Database URL, signing secret, optional server Geoapify key | API process start |
| Device preferences | Theme, saved stops, cached public data, pending GPS | App runtime |
| Database | Operators, crews, buses, routes, trips, incidents and GPS | API requests |

Only public client configuration belongs in a Flutter build. The backend's `/public/config` response advertises demo and provider capabilities without exposing its keys or passwords.

## Making your first edit

1. Create a Git branch for your change.
2. Read the single file related to the change.
3. Make one small edit.
4. Run `flutter analyze` and the relevant tests.
5. Run the app and try the affected flow.
6. Review `git diff` before committing.

The original demo's visual identity is retained, while its mock values and simulated GPS have been replaced by these data paths. `docs/design/original-demo-source.zip` is a historical reference, not a second runnable app.
