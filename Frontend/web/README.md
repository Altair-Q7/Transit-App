# Sarathy administration website

React + TypeScript portal for School Administrators and Platform Super Administrators. The existing Sarathy layout and branding are retained.

## Run against Frappe

1. Start the Sarathy Frappe site using the Backend instructions.
2. Copy `.env.example` to `.env.local` and use the site's origin for `VITE_API_BASE_URL`.
3. Run `npm ci`, then `npm run dev`. The default address is `http://127.0.0.1:5173`; this origin must be allowed by the backend.

The Frappe transport calls `/api/method/sarathy.api.dispatch` with `{path,method,body}` and unwraps Frappe's `message` envelope. Multipart document uploads and authenticated downloads use the separate native methods. Provider secrets belong on the backend, never in a `VITE_` variable.

St. Carlos is a permanent server demo tenant. Closing the tab, signing out or restarting the server does not reset its records. Its label stays visible. School membership and permissions come from the server, and the web portal accepts administrator accounts only. Crew confirmations are read-only here; crew members use their independently authenticated Android accounts.

With `VITE_API_BASE_URL` empty, the website is an explicit offline interface preview. Its browser records and demo MFA are separate from the persistent database. A connection error never switches a connected session into that preview.

## Standalone offline demo

```sh
npm ci
npm run build:demo
npm run preview:demo
```

Open `http://127.0.0.1:4174`. The separate `dist-demo/` output can also be served by any static server on localhost or HTTPS. Keep the first page open until the banner says **Ready to reopen without internet**. The browser then reopens the cached application without a server connection. A first visit on a new browser still needs access to the static files; for installation with no first-load network, use the separate Android offline APK.

| Role | Demo email |
| --- | --- |
| School Administrator | `admin@stcarlos.demo` |
| Platform Super Administrator | `platform@sarathy.demo` |

Both accounts use password `Sarathy@123` and simulated verification code `246810`. The login page can fill the selected credentials. These are fictional local sessions, not real authentication. The platform screen is the React demo counterpart of the connected native ERPNext workspace.

The offline build forces the API URL off even if an environment file contains one. Its illustrative map, images and Poppins fonts are bundled. It has no live GPS, road routing, external tiles, mail or push dependency. School settings, students, staff, vehicles, routes, trips, notices and audit records share one saved dataset across the two roles. Sign out through the profile menu to switch roles. Changes survive reload and are propagated to other tabs on the same browser origin. Different devices/browsers have independent local data.

The existing `sarathy-web-local-v2` save is retained. An unreadable save is copied to browser recovery storage before the seed is restored, with a download button shown in the workspace. A full/unavailable browser store produces an explicit warning and keeps changes in memory for that session. **Reset local demo data** requires confirmation and affects only that browser's fictional demo.

The dedicated service worker caches only the emitted static demo files. API URLs, requests with authorization, writes, external URLs and query-bearing URLs are never handled by it. A connected build unregisters this demo worker if later served at the same origin. Prefer separate origins/ports for connected and offline deployments.

## Where to read the code

- `src/api/client.ts`: Frappe/REST transport, server login and MFA, refresh/logout, uploads and downloads. Access tokens stay in memory; the rotating refresh token lives in this tab's session storage.
- `src/api/workspace.ts`: maps server DTOs into the display model, including school-local dates. Empty collections stay empty.
- `src/api/commands.ts`: translates named UI workflows into explicit allowlisted backend commands. The entire workspace, client-selected actor and arbitrary status patches are never submitted.
- `src/api/context.tsx`: supplies the active server session and acknowledged workspace to maps and document controls.
- `src/App.tsx`: navigation and application state. Connected saves wait for server acknowledgement, show validation/conflict errors, and refresh the authoritative snapshot. Multi-step saves report partial acknowledgement honestly.
- `src/Editors.tsx`, `src/RecordDetails.tsx`, `src/SettingsForms.tsx`: forms and record actions.
- `src/ConnectedMap.tsx`: lazy-loaded MapLibre map, stop selection, Geoapify place search and actual provider road routing. `components.tsx` retains the separate illustrative offline map.

MapLibre loads the backend's light/dark style and public OpenStreetMap vector tiles. Attribution remains visible. Gold stop markers are saved real coordinates. A road line appears only when the backend has an actual geometry; ordered stops are never presented as calculated road directions. GPS, demo samples, stale samples and unavailable positions are distinguished. No active trip produces a fake bus marker or live ETA. Geoapify search/routing clearly indicate an unconfigured server key.

While a signed-in tab is visible, its scoped workspace refreshes every five seconds. A disconnected session retains its last acknowledged snapshot and displays the error. Device GPS capture remains a mobile responsibility.

## Verify

```sh
npm test
npm run build
npm run build:demo
```

The test runner intentionally isolates offline regression fixtures from `.env.local`. Connected tests inject a server transport and cover actual RPC payloads, MFA/refresh, role restrictions, uploads, server-authoritative records, denied saves, concurrent changes, map coordinates and permanent demo safeguards. These tests do not claim to verify Android GPS or live tile-provider availability.

For actual browser checks against a running backend and portal, install the existing `Frontend/qa` dependencies and run:

```sh
node scripts/check-connected.mjs http://127.0.0.1:5173
```

`CHROME_EXECUTABLE` can select the local browser. Screenshots and the browser report are written to `artifacts/`. This check creates a labelled demo announcement, verifies persistence after reload, publishes it and then withdraws it with an audit reason. It also checks MapLibre, real map selection and a narrow viewport. It never resets the database.

Production builds must receive the intended `VITE_API_*` values at build time. Serve the built `dist/` with HTTPS and configure Frappe's exact frontend origin. Runtime secrets and database setup remain in Backend.
