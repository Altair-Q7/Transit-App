# Standalone offline demonstration

Sarathy Demo is an installable Android demonstration with one saved fictional
St. Carlos school. It starts without a server, SIM, Wi-Fi, map provider or email
account. The separate application ID is `in.sarathy.schooldemo.offline`, labelled
**Sarathy Demo**, so it can be installed beside the connected Sarathy app.

The connected app continues to use Frappe + ERPNext. Demo records never enter its
database. The demo uses bundled illustrations and simulated bus movement; it
does not collect GPS or calculate real road arrival times.

## Accounts

All seeded accounts use password **`Sarathy@123`**. School Administrator and Fleet
Manager use the clearly labelled local verification code **`246810`**; no message
is sent. Select a role on the welcome screen, choose its seeded account and sign
in. These credentials belong only to fictional test data.

| Role | Primary demonstration account |
| --- | --- |
| School Administrator | `admin@stcarlos.demo` |
| Fleet Manager | `fleet@stcarlos.demo` |
| Driver | `ramesh@stcarlos.demo` |
| Attendant | `anitha@stcarlos.demo` |
| Parent / Guardian | `james@stcarlos.demo` |

Additional fictional accounts remain available in each role's account selector.
The suspended Driver and restricted vehicle intentionally demonstrate eligibility
checks; use the accounts above for the main successful workflow.

## Demonstrate a connected workflow without a backend

1. Sign in as School Administrator and publish an announcement for all approved
   parents. Sign out from the account menu.
2. Sign in as Parent. The same announcement appears. The children, assigned
   routes and trips refer to the same local school records.
3. Sign in as Driver Ramesh, open assigned trip **TRP-1042** and confirm presence.
4. Sign in as Attendant Anitha and confirm her own presence. The shared trip
   becomes ready. The Driver cannot confirm on the Attendant's behalf.
5. Return to Driver and start the trip. Parent and Fleet Manager can see its
   active state and the labelled simulated route position.
6. Confirm Driver completion, then Attendant completion from their own accounts.
   Parent sees the completed trip. Missing completion still follows the existing
   School Administrator resolution workflow.
7. Close/reopen the app and sign in again. Records, approvals, notices, passwords,
   preferences and trip history remain saved. Each account retains its own
   notification-read state.

School registration, staff invitations/review, fleet certificate demonstrations,
route/trip editing, maintenance, incidents and school settings continue to use
the shared local rules. Actions requiring real services are explicitly simulated.
The initial product exclusions, including boarding/attendance/QR and payments,
remain excluded.

SQLite stores one demonstration dataset per Android installation. Switching
roles shares that dataset. Separate phones and the web demonstration have
independent local copies; they do not synchronise while disconnected. Use the
connected application and shared backend for multi-device operation.

The demonstration clock starts on **23 November 2026** to keep seeded schedules
and eligibility examples consistent. It is a scenario clock, not today's date.

## Saved data, reset and recovery

Sign out to switch accounts without resetting the school. **App preferences →
Reset demonstration** restores the fictional seed after confirmation. It does
not affect the connected application. Uninstalling Sarathy Demo or clearing its
Android storage removes its local copy, as with other locally stored apps.

An unreadable snapshot is retained in a local recovery table before a new seed
is loaded. Storage-write failures are visible in the banner; resolve device
storage before relying on the last change being saved. Demo passwords are local
fictional values; never enter a real account password here.

## Build and install Android

From `Frontend/mobile/`:

```bash
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --release --dart-define=SARATHY_OFFLINE_DEMO=true --build-name=1.3.0 --build-number=5
```

The release output is `build/app/outputs/flutter-apk/app-release.apk`. The offline
flag also selects the separate Android identity and removes internet/location
permissions. It takes precedence over any API URL in the same build invocation.

From the repository root, after packaging the local release:

```bash
adb -s YOUR_DEVICE_SERIAL install -r Frontend/releases/sarathy-offline-demo-1.3.0.apk
```

The APK uses the development installation certificate. Production signing and
public deployment remain separate release work. GitHub Actions also uploads the
verified build under **sarathy-offline-demo-apk**; APK binaries stay out of Git.

## Offline school and platform website

The React demo provides School Administrator and Platform Super Administrator
experiences. The platform account is `platform@sarathy.demo`, with the same
fictional password and local verification code. This is the offline counterpart
to the native ERPNext platform workspace; native ERPNext itself needs a server.

From `Frontend/web/`:

```bash
npm ci
npm run build:demo
npm run preview:demo
```

Open the printed localhost address, sign in and wait for **Ready to reopen
without internet**. The dedicated build caches only its bundled public static
files. It then reloads offline, including after a fresh browser process. First
installation requires that local server or an initial HTTPS visit. Opening the
HTML directly with a `file:` URL is not supported by service workers.

The output is `Frontend/web/dist-demo/`. Its ZIP can be extracted and served on
localhost with `python -m http.server 4174 --directory dist-demo`. Keep the same
browser profile and origin/port to retain its localStorage school. Both web roles
share this school, including between open tabs; platform suspension/reactivation
is visible to the school role. Browser data and the Android SQLite copy are
independent.

The normal `npm run build` preserves the connected build path. No authenticated
API responses, tokens or server documents enter the offline static cache.

## Repeat the offline device/browser checks

Only use a test emulator or explicitly authorised demo device. Enable airplane
mode and disable Wi-Fi/mobile data, then run from `Frontend/qa/`:

```bash
python offline_android.py --serial YOUR_DEMO_DEVICE --reset-demo
npm ci
BASE_URL=http://127.0.0.1:4174/ node offline-web.mjs
```

`--reset-demo` clears only `in.sarathy.schooldemo.offline`. The Android check uses
cold process starts and independent logins while retaining SQLite between roles.
The web check disables browser networking, changes school data, switches roles,
tests cross-tab status propagation and reopens a fresh browser process offline.
Reports/screenshots go to ignored `Frontend/qa/artifacts/`.

See [repository cleanup and CI](repository-maintenance.md) for preserved archives,
source-size measurements and workflow reproduction. See [connected verification](../../Backend/docs/verification.md)
for the separate server-backed baseline and remaining production features.
