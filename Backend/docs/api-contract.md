# Frappe API contract

This is the current contract after the approved Frappe + ERPNext switch. The retired FastAPI prototype is preserved in Git history and a verified external archive; it is outside the active app tree. See [repository maintenance](../../Frontend/docs/repository-maintenance.md).

## Transport and identity

Origin locally: `http://127.0.0.1:8001`.

Send **POST `/api/method/sarathy.api.dispatch`** with:

```json
{"path":"/workspace","method":"GET","body":{}}
```

Successful responses are `{ "message": <result> }`. Failures use the appropriate HTTP status and `{ "message": { "detail": "Human-readable error" } }`. Native Frappe authentication can also return `exc_type` on a rejected bearer before dispatch; clients handle HTTP401 by refreshing once, then request sign-in.

JSON record keys use camelCase. Tokens never appear in URLs. Public account workflows omit Authorization; authenticated workflows send `Authorization: Bearer <accessToken>`. Passwords are managed by native Frappe Users. Random opaque access/refresh tokens are stored only as keyed hashes in private session records. Access expires after15minutes; refresh rotates both tokens and expires after14days. School membership and account state are checked on every request.

Roles: `superAdmin`, `schoolAdmin`, `fleetManager`, `driver`, `attendant`, `parent`. Native User IDs are emails internally; DTOs preserve stable `custom_sarathy_id` values for the apps. A demo platform account can only manage demo schools. Website Users receive no direct custom-DocType or ERPNext Desk administration permissions.

## Logical account operations

All of these use logical `method: "POST"`:

| Path | Body / result |
| --- | --- |
| `/auth/login` | `{contact,password,schoolId?}` → session or MFA challenge |
| `/auth/verify` | `{challengeId,code}` → session |
| `/auth/refresh` | `{refreshToken}` → rotated session; omit bearer |
| `/auth/logout` | `{refreshToken}` + bearer → revocation |
| `/auth/password` | `{oldPassword,newPassword}` + bearer |
| `/auth/invitations/verify` | `{token,contact}` → bound verification challenge |
| `/auth/invitations/accept` | `{token,contact,challengeId,code,password}` |
| `/auth/recovery/request` | `{contact}` → generic recovery response |
| `/auth/recovery/confirm` | `{challengeId,code,password}` |

Session: `{accessToken,refreshToken,expiresIn,user:{id,name,email,phone,role,schoolId,schoolName,isDemo,contactVerified}}`.

MFA challenge: `{mfaRequired:true,challengeId,expiresIn,demoCode?}`. Fixed `246810` is available only for explicitly marked demo users in a demo school. Real accounts require configured outgoing Frappe email. Invitations expire, are contact/user/membership-bound and single-use. Contact activation, staff verification, administrator activation and guardian-link approval are separate steps. Initial invited primary administrators may complete school onboarding before platform activation; additional administrators need an existing school administrator to activate them.

Login/challenge/recovery throttles and code attempts persist in MariaDB. Account identity fields cannot be changed through native self-edit APIs.

## Workspace read model

Logical GET `/workspace` returns:

`{currentUser,school,revision,serverTime,schools,administrators,staff,guardians,children,vehicles,documents,routes,trips,incidents,announcements,maintenance,notifications,audit,tracking,config}`.

All arrays exist; inaccessible records are omitted. Driver/Attendant records are assignment-scoped. Unverified staff receive a restricted personal workspace. Parents see only approved child links and their routes/trips, with fleet internals and staff personal records removed. Audit is read-only. Clients poll snapshots, which also maintain authenticated crew presence; this implementation does not claim an SSE transport.

Important DTOs:

- Vehicle: `{id,registration,name,model,seats,status,approved,odometer,...}`; variable registration fields live in `data_json` server-side. Parent projections omit internal vehicle identifiers/maintenance details.
- Staff: `{id,name,email,phone,role,status,licence,licenceExpiry,identityDocument,contactVerified,vehicleIds}`; private fields are role-filtered.
- Route: `{id,code,name,distance,stops:[{id,name,time,latitude,longitude}],geometry?}`. Coordinates are real numbers; GeoJSON geometry uses longitude,latitude.
- Trip: `{id,routeId,vehicleId,driverId,attendantId,title,startTime,endTime,status,driverConfirmed,attendantConfirmed,driverCompletion,attendantCompletion,operationalStatus,delayMinutes,recurring,notes,routeSnapshot,locationMode,replacementRequired,interruptionReason}`. Datetimes are ISO UTC. Completed trips keep route snapshots.
- Document: `{id,vehicleId,name,number,expiry,status,version,downloadUrl,asset}`; only stored private files receive download URLs.

## Transactional commands

Logical POST `/commands`:

```json
{"name":"trip.presence","payload":{"id":"TRP-1042"},"idempotencyKey":"unique-request-uuid","expectedVersion":12}
```

Returns `{workspace,result,revision}`. A replay with the same school/user/key and canonical body returns the original result. Different content under the same key fails409. A stale `expectedVersion` fails409. The server serialises allocation decisions per school, rejects overlaps and audits the authenticated actor. It never accepts a workspace replacement or arbitrary permission/verification patch.

Commands:

- Trips: `trip.save`, `trip.recurring`, `trip.presence`, `trip.start`, `trip.complete`, `trip.resolve`, `trip.cancel`, `trip.interrupt`, `trip.replaceAttendant`, `trip.resume`.
- People: `staff.invite`, `staff.submit`, `staff.beginReview`, `staff.review`, `staff.suspend`, `student.save`, `guardian.invite`, `guardian.link`.
- Fleet: `vehicle.draft`, `vehicle.document.submit`, `vehicle.document.renew`, `vehicle.document.review`, `vehicle.approve`, `route.save`, `maintenance.save`, `maintenance.complete`, `odometer.record`, `fuel.record`, `inspection.record`.
- Communication: `incident.report`, `incident.resolve`, `announcement.save`, `announcement.withdraw`, `notification.read`, `notification.readAll`.
- School: `administrator.invite`, `administrator.activate`, `administrator.primary`, `school.profile`, `school.preferences`, `school.documentPolicy`, `school.onboardingComplete`.
- Platform: `school.invite`, `school.onboarding` (demo simulation only), `school.activate`, `school.suspend`.

Payloads are explicitly allowlisted in `services/commands.py`. Parent has no operational mutation access. Fleet Manager cannot register vehicles, review staff, approve vehicles or publish notices. Driver alone starts/resumes; crew confirm their own presence/completion. Starting/resuming requires both eligible assigned crew online. Only School Administrator can resolve pending completion with a reason; missing confirmation history remains intact. Attendant replacement is performed while interrupted and requires replacement confirmation before resuming.

## Private document bytes

These are direct Frappe methods, not JSON dispatch:

- POST `/api/method/sarathy.api.upload_document`, multipart `file`, `document_id`, bearer → `{message:{workspace,result}}`.
- GET `/api/method/sarathy.api.download_document?document_id=...`, bearer → scoped binary PNG/JPEG/PDF.

Uploads are limited to10MiB, checked by signature and stored privately in the site volume. Upload does not verify a document. Verified/superseded records need a replacement version. Native ERPNext file URLs are not exposed as public shortcuts.

## GPS

- Logical POST `/trips/{id}/tracking-session`: `{deviceId,source:"gps"|"demo"}` → `{trackingSessionId,updateSeconds,staleSeconds,source,nextSequence}`.
- Logical POST `/trips/{id}/locations`: `{trackingSessionId,samples:[{sampleId,sequence,capturedAt,latitude,longitude,accuracy,speed?,heading?,source}]}`.
- Response: `{accepted:[sampleIds],duplicates:[sampleIds],rejected:[{sampleId,reason}],lastSample,tracking}`.
- Logical GET `/trips/{id}/tracking` → last known bus position and provenance/freshness.
- Logical GET `/trips/{id}/history` → staff-scoped ordered history; parents cannot fetch raw historical movement.

Only the assigned verified Driver can publish during an active/interrupted/pending trip. Sessions bind driver, login and device; a new device invalidates the earlier device session. Sequence is an integer0..2147483647; clients use server `nextSequence` and durable per-session counters, never epoch milliseconds. Maximum100samples per batch. Validation covers finite/ranged coordinates, timezone-aware capture times, future timestamps, accuracy, speed, capture/sequence consistency and implausible movement. IDs/content are idempotent. Late uploads never move the latest position backwards or appear freshly captured. Ended trips refuse new telemetry. Simulation is explicitly marked and demo-school-only.

Flutter commits samples to SQLite before sending. Acknowledged/rejected samples are removed individually; offline failures retain samples. Rejected old-device-session samples remain locally quarantined so they do not block the current session. Collection ends on final completion/sign-out. Android uses a visible foreground location notification. Parents see bus location, never a child GPS coordinate. Current ETA is `null`; no invented road/traffic ETA is returned.

## Maps

- Logical GET `/maps/style.json?theme=dark|light` → complete MapLibre style JSON.
- GET `/api/method/sarathy.api.map_style?theme=dark|light` → raw public style for native renderers.
- Logical GET `/maps/config` → provider availability and attribution.
- Authenticated logical GET `/maps/search?q=...` → Geoapify search results.
- Authenticated logical POST `/maps/route`: `{waypoints:[{latitude,longitude}],mode:"bus",saveRouteId?}` → road geometry/distance/duration. Saving requires a School Administrator, matching current stops and no active route trip.

OpenFreeMap/OpenMapTiles/OpenStreetMap attribution is retained. Geoapify keys stay in site configuration. Missing keys, provider errors and quotas return clear failures; no fallback fabricates directions or ETA.
