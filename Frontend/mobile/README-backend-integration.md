# Android connected mode

The Flutter app has two explicit modes:

- `flutter run` without a configured URL retains the local UI preview used for design regression tests.
- A configured `SARATHY_API_BASE_URL` connects to the Frappe/ERPNext Sarathy application. St. Carlos is then a permanent server demo school; changes are saved in the backend and are not reset by restarting the phone.

```sh
adb reverse tcp:8001 tcp:8001
flutter run --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
flutter build apk --release --dart-define=SARATHY_API_BASE_URL=https://your-sarathy-host.example
```

`lib/data/api_client.dart` translates logical API paths into the Frappe `sarathy.api.dispatch` RPC envelope. Authenticated requests carry a bearer token. Login, verification, refresh, invitation and recovery requests deliberately omit it. Tokens use Android encrypted secure storage. Binary document download and multipart upload use the dedicated Frappe methods.

`lib/data/connected_state.dart` translates scoped server snapshots into existing screen models. Mutations await server acknowledgement; failed requests show an error and retain the previous server snapshot. `AppState()` without an API remains synchronous where needed by the original preview tests. School data is refreshed every 12 seconds while signed in, which also supplies the crew presence heartbeat.

`lib/features/trip_roles/live_route_map.dart` uses native MapLibre with the server's light/dark OSM vector style. Attribution remains visible. Stop connections are explicitly labelled if road geometry is unavailable. Address search and road routing require a configured Geoapify provider; manual stop coordinates and keyless OSM maps work without it.

`lib/data/tracking_service.dart` collects GPS only for the assigned Driver after an explicit trip start/enable action and Android permission. Android shows an ongoing foreground location notification. Attendants and parents do not request location. Samples are written to a SQLite outbox before upload, retain their UUID and capture timestamp across retries, and are removed only after individual server acknowledgement/rejection or a confirmed terminal trip state. Signing out stops collection but preserves unsent points. The next sign-in of that driver can resume the active trip using **Enable trip GPS**. App termination requires reopening and enabling the active trip; an Android foreground service cannot promise recovery after a force-stop.

Demo credentials: `admin@stcarlos.demo`, `fleet@stcarlos.demo`, `ramesh@stcarlos.demo`, `anitha@stcarlos.demo`, `james@stcarlos.demo`; password `Sarathy@123`. Administrator/Fleet Manager demo verification code: `246810`. The server determines the signed-in role. Platform Super Administrator remains a web workspace.

Vehicle certificate image upload/download uses the scoped server file endpoints. The mobile image viewer supports PNG/JPEG; PDF inspection uses the school web workspace at this stage.

Verification commands:

```sh
flutter analyze
flutter test
flutter build apk --release --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
```

Automated HTTP tests use Frappe response envelopes and a captured fictional server workspace. GPS tests use SQLite and a controlled position stream to verify durable offline replay, UUID preservation and rejection of Android mock positions; they do not constitute a physical GPS accuracy test. Real phone GPS/background collection must be checked on Android with the user's permission.
