# Maps and Geoapify

## Responsibilities

| Component | Responsibility |
|---|---|
| OpenStreetMap | Geographic source data |
| MapLibre Flutter | Draws the map, stop markers, route lines, and bus position |
| Tile provider | Hosts the map style, fonts, sprites, and vector tiles |
| Geoapify server API | Optional address autocomplete and walking directions |
| Sarathy backend | Authoritative operator routes/stops, trips, GPS, and approximate arrivals |

## Start without an account

The default map uses [OpenFreeMap's public Liberty style](https://openfreemap.org/quick_start/), based on OpenStreetMap. It needs no API key. This makes the app runnable while you learn it. The app does not download offline map regions or bulk tiles.

The shared implementation is `sarathy_app/lib/features/map/widgets/transit_map.dart`. It draws route/walking lines and stop/bus circles from GeoJSON. Coordinates in GeoJSON are `[longitude, latitude]`; `GeoPoint` exposes named latitude and longitude fields to reduce mixups.

## Use Geoapify tiles

Get a restricted map/tile key in your Geoapify account. In the ignored `sarathy_app/config.local.json`:

```json
{
  "API_BASE_URL": "http://localhost:8000/api/v1",
  "GEOAPIFY_MAP_KEY": "your-restricted-public-tile-key"
}
```

```bash
cd sarathy_app
flutter run -d chrome --web-port 8787 --dart-define-from-file=config.local.json
```

The selected style becomes `https://maps.geoapify.com/v1/styles/osm-bright/style.json?apiKey=...`. You can set `MAP_STYLE_URL` to a custom compatible style instead.

Map keys embedded in Flutter are visible to users. Browser origin restrictions do not automatically protect native mobile requests; configure mobile restrictions with the provider. The app keeps provider/source attribution visible below the map and retains MapLibre's attribution control.

## Enable place search and walking directions

For Docker, put the server key in a root `.env` copied from `.env.example`:

```dotenv
GEOAPIFY_API_KEY=your-server-key
```

Then recreate the backend so it receives the environment change:

```bash
docker compose up -d
```

For Python directly, put it in `backend/.env` and restart the API.

The app sends `/geo/search` and `/geo/walk` requests to its backend. The backend adds the server credential, limits requests, and handles provider errors. Missing configuration produces an actionable unavailable message; ordinary stop/route search and maps still work.

Search is biased to India. Walking directions require a passenger location or a selected starting place. A walking line is separate from the bus's operator-provided route.

## Transit data is separate

Geoapify documents transit routing modes, but dependable local private-bus schedules and live feeds need coverage verification. Sarathy currently finds direct journeys from its own ordered stops, shows GPS-based stop arrivals and tracks buses. Import verified operator data, preferably GTFS when available, before publishing schedules. Transfer planning can later use a dedicated transit router with those feeds.

## Platform requirements

MapLibre `0.28.0` is pinned and supports Android, iOS and web. Android needs JDK 21 and API 24+. iOS needs 15.5+. Web needs WebGL2. The remaining Flutter desktop targets can render lists/screens, but MapLibre displays an unavailable message there.

References: [MapLibre setup](https://maplibre.org/flutter-maplibre-gl/getting-started/), [Geoapify maps](https://apidocs.geoapify.com/docs/maps/), [Geoapify autocomplete](https://apidocs.geoapify.com/docs/geocoding/address-autocomplete/), [Geoapify routing](https://apidocs.geoapify.com/docs/routing/), [OSM tile policy](https://operations.osmfoundation.org/policies/tiles/). Do not switch production autocomplete to public Nominatim; its [usage policy](https://operations.osmfoundation.org/policies/nominatim/) prohibits that use.
