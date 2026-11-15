# Sarathy

Your journey, guided. A Flutter passenger app with crew GPS tracking and an operator workspace, backed by a Python API.

## Hosted testing release

The backend is live at **https://sarathy-demo-api.onrender.com**, with
[API documentation](https://sarathy-demo-api.onrender.com/docs) and a
[readiness check](https://sarathy-demo-api.onrender.com/readyz).
The source is on [feat/passenger-demo-render](https://github.com/Altair-Q7/Transit-App/tree/feat/passenger-demo-render).

The Android demo build uses this hosted API. **More → Try the demo** offers one
operator and two crew accounts; passengers browse as guests. This explicit
testing build can prefill the disposable demo password. Normal builds carry no
staff password. See [Demo testing](docs/demo-testing.md).

All three Render resources are free. Cold starts are expected; the current free
database expires **15 December 2026**. A public pilot still needs verified routes
and device field testing.

## Start here

You only need to learn three folders:

```text
Transit-App/
├── sarathy_app/  Flutter: screens, app state, API client, and maps
├── backend/      Python: authentication, fleet data, trips, GPS, and arrivals
└── docs/         Setup instructions, a code guide, tests, and product documents
```

Root files such as this README and `docker-compose.yml` are project entry points. Generated files and local secrets are ignored by Git.

1. Follow [Run locally](docs/getting-started.md).
2. Take the [code tour](docs/code-guide.md) to understand where a change belongs.
3. Use [Testing](docs/testing.md) to verify changes.
4. Try the [three-account demo](docs/demo-testing.md).
5. Deploy the [free Render testing backend](docs/render.md).
6. Read [Maps and configuration](docs/maps.md) when enabling Geoapify.

## Quick start

From the repository root:

```bash
docker compose up --build -d
cd sarathy_app
flutter pub get
flutter run -d chrome --web-port 8787
```

The API runs at <http://localhost:8000> and its interactive reference at <http://localhost:8000/docs>. Docker applies database migrations and initializes a labelled **sample** fleet in the persistent `demo_testing_data` volume. Passengers browse without signing in. Seeding creates no running trips or GPS positions.

Three local demo accounts:

| Workspace | Account | Password |
|---|---|---|
| Operator | `operator@demo.sarathy.app` | `SarathyDemo2026!` |
| Crew 1 | `9999000001` | `SarathyDemo2026!` |
| Crew 2 | `9999000002` | `SarathyDemo2026!` |

These are disposable testing accounts. Set `DEMO_ACCOUNT_PASSWORD` in the root `.env` to choose a different initial local password. Render generates its own password; it does not use this local default. Re-running the seed preserves existing passwords. See [demo testing](docs/demo-testing.md) for password resets and the full flow.

## What works

- Guest passenger Explore, Plan trip, Saved and More tabs; map/list browsing and nearby stops.
- Direct journey search between ordered route stops, stop/route search and service alerts.
- Route and stop details, approximate arrivals, and passenger tracking from real crew GPS.
- Crew authentication, trip start/end, location sharing, durable pending GPS uploads, and incident reports.
- Operator fleet overview, bus/route/crew management, incident verification and work status.
- Persistent theme, favourites and cached stop/route information; loading/error/retry states and explicit stale positions.
- OpenStreetMap-based maps rendered by MapLibre; Geoapify tiles, address search, and walking routes when configured.

The demo branding, launcher artwork, themes, and passenger/crew/operator flows live in `sarathy_app`. Original product material and the earlier source archive remain in [docs/design](docs/design). [Product direction](docs/product-direction.md) explains the features inspired by OneBusAway, Transit and Citymapper. [Open-source components](docs/open-source.md) explains the stack and licensing boundaries.

## Current limits

Sample stops and straight route segments need operator verification. Arrivals use recent GPS and route distance; schedules, traffic prediction and transfer planning need additional data. Live data refreshes every five seconds; provider capabilities refresh less frequently. Web GPS works while the page is active; Android/iOS screen-lock behavior needs testing on fleet devices. English is the current UI language. [Readiness](docs/readiness.md) records validation and remaining release work.
