# Test with three demo accounts

Passengers use the app without an account. Staff testing uses one operator and two crew members in the same sample fleet.

| Role | Sign-in identifier | Initial local password |
|---|---|---|
| Operator | `operator@demo.sarathy.app` | `SarathyDemo2026!` |
| Crew 1 | `9999000001` | `SarathyDemo2026!` |
| Crew 2 | `9999000002` | `SarathyDemo2026!` |

The root Docker Compose setup uses that password unless `DEMO_ACCOUNT_PASSWORD` is set in the root `.env`. On Render, use the generated `DEMO_ACCOUNT_PASSWORD` from the API service's environment instead. These identifiers are testing fixtures, not actual staff contact information.

The current hosted API is `https://sarathy-demo-api.onrender.com/api/v1`.
The Android demo installed on the connected phone uses this URL. Open **More →
Try the demo**, choose an account and press **Sign in**; the explicit demo build
prefills its disposable password. Ordinary builds require manual password entry.
The generated hosted password and URL are also stored locally in the ignored
`.env.demo.render` file; the local Docker password above is different.

## Sample fleet

| Bus | Suggested route for testing | Ordered stops |
|---|---|---|
| `DEMO-01` | Demo · Aluva → Edappally | Aluva Metro → Companypady → Kalamassery → Edappally |
| `DEMO-02` | Demo · Edappally → Kakkanad | Edappally → Palarivattom → Vazhakkala → Kakkanad Civil Station |

These are illustrative coordinates and straight route segments. They are not verified timetables or an actual service announcement. Seeding creates no active trips, GPS or fixed arrival times.

## Start the demo

Follow [Getting started](getting-started.md) for the local API and Flutter app, or [Render](render.md) for a hosted test API. The seed is enabled only in `development` or the explicitly named `demo` environment.

Open separate browser profiles or use two devices when testing both crew members simultaneously. Signing into a different staff account in one running app replaces that app's staff session.

## Passenger flow

1. In **Explore**, switch between map and list, search for Aluva Metro, and open the stop.
2. Save the stop. Confirm it appears in **Saved** after restarting the app.
3. In **Plan trip**, choose Aluva Metro → Edappally. Expect the direct sample route. Reverse the endpoints: there is no reverse service unless the operator has created that direction.
4. Before a crew trip starts, expect no live bus. The route can still be explored.
5. Deny passenger location and repeat manual stop search. Location permission should be optional for browsing.

## Crew and live tracking

1. In **More**, choose Crew 1 or **Crew sign in**. Enter the appropriate demo password.
2. Select `DEMO-01` and `Demo · Aluva → Edappally`. Start the trip and allow device location.
3. Check the sharing state, last capture/upload and pending count. Use another app instance as a guest to see the active bus and its actual position.
4. Pause sharing for more than 30 seconds. Passenger tracking should show stale information and stop presenting a fresh GPS-based arrival estimate. Resume sharing to recover.
5. On the second crew device/profile, use Crew 2 with `DEMO-02` and the other route. Both buses should be visible independently. A bus already on an active trip must not start a second trip.
6. Briefly disconnect a crew device while sharing. Pending points should retain their original capture times and upload on recovery. An old upload must not look newly captured.
7. Sign out and back in during a trip. The active trip is restored; choose Resume to restart local sharing. Sign-out itself must stop the local GPS subscription.
8. End both trips when finished. They should leave passenger active-bus results and local sharing should stop.

A device far from these Kerala sample routes sends its real location. Its route arrival estimate will be unavailable. For an arrival test, use a device near the route or explicitly controlled test GPS in browser developer tools/emulator controls. Keep simulated positions restricted to this labelled demo fleet.

### Optional controlled route playback

To test passenger movement without travelling to the sample route, run this explicit command from the repository root in a terminal with Python 3.10 or later:

```bash
python3 backend/ops/play_demo.py --crew 9999000001
```

It prompts for the demo password, signs into the demo fleet, starts a trip on `DEMO-01`, and sends simulated positions over five minutes. Use `--crew 9999000002` for `DEMO-02`; add `--api https://YOUR-SERVICE.onrender.com/api/v1` for Render. Keep that crew signed out of active sharing while the script runs.

The tool requires the server's explicit demo mode and a sample route. It prints `SIMULATED GPS` and attempts to end its trip on completion or Ctrl+C. If the network prevents cleanup, sign in as that crew member and end the trip in the app. This tests the API-to-passenger path; test real device capture and permissions separately.

## Operator and incident flow

1. Sign in as the operator in a separate app instance.
2. Check fleet totals and active trips. Add or edit a test bus, route/stops and crew member, then refresh and confirm the changes.
3. Stop a route's active trip before editing its stops. Deactivating a bus with an active trip should be rejected by the API.
4. From crew, report a traffic delay or breakdown with a clear test note. Before verification, it should not appear in passenger service updates.
5. As operator, verify the report. Confirm the public alert appears, move the work to in progress, then resolve it. The public alert should disappear after resolution.

The operator UI/API confines management to that operator's fleet. Detailed tenant-boundary cases are covered by backend tests; a second operator is not one of the three seeded accounts.

## Resetting test passwords and data

The seed preserves existing passwords and records on restart. To deliberately replace the three local demo passwords, first set the desired `DEMO_ACCOUNT_PASSWORD` in the root `.env`, then run:

```bash
docker compose up -d
docker compose exec backend python -m app.cli.seed_demo --reset-passwords
```

This resets passwords; it does not erase trips or undo route edits. It requires demo seeding to remain explicitly enabled. A cloud reset must be run deliberately against that demo database; changing the Render environment value alone does not reset existing accounts. Free Render web services do not provide an interactive shell, so use a reviewed temporary startup maintenance command if a hosted reset is needed.

The local database lives in Docker's `demo_testing_data` volume. Keep it for ordinary testing; deleting that volume is a destructive fresh start. The earlier learning seed (`app.cli.seed`, `operator@example.com`) belongs to the historical setup and is not needed for this three-account demo.
