# Open-source tools and map data

Sarathy's core testing flow uses open-source libraries and open map data. It does not require a paid map key.

| Tool or data | Role |
|---|---|
| Flutter / Dart | Passenger, crew and operator application |
| MapLibre Flutter | Interactive vector maps, route lines and GPS markers |
| OpenStreetMap / OpenMapTiles | Underlying geographic map data/schema, with attribution |
| OpenFreeMap | Default hosted OSM-based style/tiles, usable without an API key |
| Python / FastAPI | Backend HTTP API and validation |
| SQLAlchemy / Alembic | Database models and reproducible migrations |
| PostgreSQL | Persistent database suitable for Render |
| Redis protocol / Valkey-compatible cache | Shared rate limits and transient cache; the database remains authoritative for trip positions |
| PyJWT / Argon2 | Signed staff sessions and password hashing |
| Pytest / Flutter Test | Regression and interaction checks |

Dependency licenses are retained in their packages and Flutter's license view. OpenStreetMap data requires attribution under its own terms. This document lists the components used; it does not change the ownership/license of Sarathy itself.

## Services and optional integrations

Render is the requested hosting provider. Hosting a stack made from open-source components does not make the hosting service itself open source. The free Blueprint uses its managed Postgres and Redis-compatible Key Value resources.

The default map uses [OpenFreeMap](https://openfreemap.org/quick_start/). Stop search and direct journey search use Sarathy's own database. Those essential flows work without Geoapify.

The existing optional Geoapify adapter provides address search and walking routes when a server key is configured. It is a hosted API, not an open-source component. It can remain disabled for an entirely key-free core experience. Self-hosted geocoding and walking engines can later replace that adapter if required; a global routing engine and its map data do not fit inside a small free API instance.

Do not bulk-download tiles from the public OpenStreetMap tile server or use public Nominatim for autocomplete. The configured provider and attribution stay visible. See [maps.md](maps.md).
