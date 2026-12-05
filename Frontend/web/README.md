# Sarathy administration website

React + TypeScript portal for School Administrators and Platform Super Administrators. The existing Sarathy layout and branding are retained.

## Run against Frappe

1. Start the Sarathy Frappe site using the Backend instructions.
2. Copy `.env.example` to `.env.local` and use the site's origin for `VITE_API_BASE_URL`.
3. Run `npm ci`, then `npm run dev`. The default address is `http://127.0.0.1:5173`; this origin must be allowed by the backend.

The Frappe transport calls `/api/method/sarathy.api.dispatch` with `{path,method,body}` and unwraps Frappe's `message` envelope. Multipart document uploads and authenticated downloads use the separate native methods. Provider secrets belong on the backend, never in a `VITE_` variable.

St. Carlos is a permanent server demo tenant. Closing the tab, signing out or restarting the server does not reset its records. Its label stays visible. School membership and permissions come from the server, and the web portal accepts administrator accounts only. Crew confirmations are read-only here; crew members use their independently authenticated Android accounts.

With `VITE_API_BASE_URL` empty, the website is an explicit offline interface preview. Its browser records and demo MFA are separate from the persistent database. A connection error never switches a connected session into that preview.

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
```

The test runner intentionally isolates offline regression fixtures from `.env.local`. Connected tests inject a server transport and cover actual RPC payloads, MFA/refresh, role restrictions, uploads, server-authoritative records, denied saves, concurrent changes, map coordinates and permanent demo safeguards. These tests do not claim to verify Android GPS or live tile-provider availability.

For actual browser checks against a running backend and portal, install the existing `Frontend/qa` dependencies and run:

```sh
node scripts/check-connected.mjs http://127.0.0.1:5173
```

`CHROME_EXECUTABLE` can select the local browser. Screenshots and the browser report are written to `artifacts/`. This check creates a labelled demo announcement, verifies persistence after reload, publishes it and then withdraws it with an audit reason. It also checks MapLibre, real map selection and a narrow viewport. It never resets the database.

Production builds must receive the intended `VITE_API_*` values at build time. Serve the built `dist/` with HTTPS and configure Frappe's exact frontend origin. Runtime secrets and database setup remain in Backend.
