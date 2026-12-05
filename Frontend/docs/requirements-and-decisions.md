# Requirements and implementation decisions

This document records the frontend contract. Verified results are recorded separately in `verification.md` after checks run.

## Source precedence

1. The user's frontend brief and subsequent request: Flutter for the original four Android roles plus a native School Administrator workspace; React and TypeScript for the two web administration roles; mock data and local state only.
2. `Docs/Sarathy.docx`, revision 4, modified 22 November 2026 at 17:42 UTC. Chapters 1–4 and the appended **Frontend Screen Inventory & Reference Mapping** govern the demonstration.
3. Files in `Design/` establish appearance. Written requirements override features and permissions pictured in the boards.
4. `Docs/Sarathy.pdf` is an earlier export from 17:26 UTC. Its proposed Chapters 5–10 are not part of the latest Word document's body, although the Word table of contents still mentions them.
5. `Assets/` contains the supplied fictional photos and certificates. Relevant assets can be copied into application bundles; source files remain untouched.
6. `Backup/sarathy_app/` is an earlier transit application. Its passenger/operator roles, API client, actual location service and hosting settings are outside this school-frontend task. The new implementation uses the school requirements and new design system.

## Application boundaries

| Application | Roles | Main responsibilities |
|---|---|---|
| `mobile/` | School Administrator | Native school dashboard, staff review, students/guardian relationships, vehicle wizard/approval, routes/scheduling, pending completion, announcements, settings and audit |
| `mobile/` | Fleet Manager | Existing fleet records, maintenance, fuel/odometer/inspections, compliant scheduling, operational coordination |
| `mobile/` | Driver | Assigned trips/vehicles, independent confirmations, trip start/end, simulated location, manual records, incident reports |
| `mobile/` | Attendant | Assigned trips, independent confirmations, static route information, safety/operational reports |
| `mobile/` | Parent / Guardian | Approved linked children, relevant trip/route/location information, notices and history |
| `web/` | Platform Super Administrator | Invitation-based school onboarding, suspension/reactivation, escalations, platform oversight/settings/audit |
| `web/` | School Administrator | School/admin settings, staff verification, students/guardian links, vehicle wizard/approval, routes/schedules, incidents/announcements/reports |

School Administrator has both a native Flutter workspace and a responsive web workspace. Platform Super Administrator uses the web portal. Mobile and web are separate local demonstrations. Changes do not synchronise between the applications.

## Shared demonstration scenario

`shared/demo-scenario.json` names the fictional St. Carlos Higher Secondary School and its three buses, three drivers, three attendants, three parents, three students, school administrator and fleet manager. The platform administrator is an additional platform account. The scenario includes a scheduled journey, an active simulated journey, an ineligible assignment, an afternoon schedule and completed history.

The first parent has two approved children, the second is another approved guardian for one of those children, and the third has a separate child. This demonstrates both permitted relationship directions without granting a parent the whole student directory. Product data is fictional and dates/statuses are demonstration values.

`shared/brand/` contains a code-drawn interpretation of the supplied S-road/bus mark. `shared/fonts/` bundles Poppins and its SIL Open Font License. The app copies make runtime assets available without external font or image calls.

## Workflow safeguards to demonstrate

- **ONB-01–07 / AUTH-02–09:** invitation entry, role-specific mock MFA, recovery and session states; no public registration. These are local interaction simulations, not security controls.
- **PAR-01–03:** only school-approved child links and relevant assignments/notices are visible to the selected parent.
- **VEH-01–06:** required document types are configurable. Missing, rejected, unreviewed or expired mandatory records block operational approval; renewal upload does not verify itself. Only the School Administrator gives final approval.
- **TRP-01–08:** reject overlapping vehicle, driver and attendant assignments and ineligible staff/vehicles. One person cannot provide the other's confirmation.
- **§3.8:** distinguish lifecycle states from operational overlays. Driver and Attendant independently confirm presence and completion. School Administrator resolution of pending completion requires a recorded reason. Historical trips are preserved.
- **GPS-01–09:** local illustrative bus movement only, scoped to an authorised trip. Distinguish simulation, live simulation, last known, offline and completed. Simulate buffered updates without requesting device location or contacting a map provider.
- **§3.11–3.12:** fuel and odometer entries are manual, incidents have reporters/timestamps and recorded resolutions, operational changes do not silently replace history.
- **ANN-01–04 / §3.14:** School Administrator notices have school/route audiences and publication histories; important mutations append local audit events.

## Features deliberately left out

No student attendance, boarding/check-out, QR workflows, pickup-person registry, complex handovers, public school/staff/parent sign-up, parent Add Child, parent incident reporting, fee collection, payments, dedicated GPS hardware or vehicle telemetry. Fleet Manager vehicle registration and Attendant live GPS are explicitly unresolved permissions in the latest document and remain unavailable. Fleet Manager does not create/verify staff, grant final vehicle approval, publish school announcements or open administrative audit records.

The detailed route-management section is marked Proposed, while routes and stops are in the written initial scope. The demonstration presents the necessary route/assignment concepts as local workflows; it does not settle the production policy or data model. Likewise, suggested document checklists, reminder intervals, notification channels and freshness thresholds are labelled mock institution settings, not legal or provider decisions.

## Future integration boundary

Screens call local state/domain methods, not `fetch`, HTTP clients, GPS plugins or notification SDKs. Future authenticated services must replace these local boundaries and re-enforce ownership, eligibility, tenant isolation and audit rules on the server. Client-side role presentation cannot provide those guarantees. Production credentials, identity storage, actual document storage and messaging are intentionally absent.
