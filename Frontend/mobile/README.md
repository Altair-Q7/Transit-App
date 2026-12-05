# Sarathy Android application

Flutter mobile workspaces for School Administrator, Fleet Manager, Driver, Attendant and Parent / Guardian. Platform Super Administrator uses the web application.

Read [backend integration and device testing](README-backend-integration.md) for connected mode, demo accounts, maps, GPS and verification commands.

## Code layout

- `lib/data/`: screen models, local preview rules, API transport, authoritative workspace mapping and durable driver GPS.
- `lib/features/`: role-specific screens and workflows. School Administrator and Fleet Manager use shared workspace navigation.
- `lib/shared/`: reusable cards, dialogs, navigation, document viewer and server status.
- `lib/core/theme.dart`: paired light/dark semantic colours. Prefer `AppPalette` over a hardcoded text or background colour.
- `test/`: lifecycle, permissions, dark UI, authentication, invitation, backend transport and GPS outbox checks.

`AppState()` is the explicit local preview. `AppState(api: SarathyApi(...))` uses server state. The preview is kept for learning and visual regression tests; it does not silently replace a failed backend request.
