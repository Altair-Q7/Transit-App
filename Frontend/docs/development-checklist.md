# Sarathy development checklist

Updated 27 December 2026. The machine-readable companion is `Backend/development-status.json`. A checked task has verification evidence; it does not mean public deployment is complete.

- [x] Persistent offline Android demo with a separate package and shared SQLite school records.
- [x] Explicit offline React build with shared administrator records, bundled fonts/maps and static offline cache.
- [x] Prepared `demo/` folder, release APK and launcher for offline and actual connected workspaces.
- [x] Verify actual native ERPNext and connected School Administrator sign-in from the launcher.
- [x] Verify the offline Android release in airplane mode across all roles, restarts, shared notices and independent trip completion.
- [x] Archive retired prototype and unused assets before removing active duplicates; preserve original reference folders and Git history.
- [x] Verify current-path CI commands locally, including an isolated fresh ERPNext install, repeated setup and 50 integration groups.

- [x] Complete application blueprint and build/completion procedures; Word document visually checked.
- [x] Isolated Frappe + ERPNext backend.
- [x] Permanent St. Carlos demo school retained across restarts.
- [x] Shared web/Android login, MFA and server snapshots.
- [x] Backend roles, school isolation and trip workflow tests.
- [x] Actual web map, responsive pages and system dark mode.
- [x] Actual Android release map rendering on A142.
- [x] Finish physical Android GPS and offline-queue checks.
- [x] Finish browser private-document upload/download workflow.
- [x] Build custom ERPNext Desk workspace for Super Administrator.
- [x] Verify native Desk roles, MFA, data scope and school actions in the 4 December build.
- [x] Complete current native API dispatch hardening; 17 platform test groups passed with real HTTP.
- [x] Verify packaged image, repeat setup, backup restore and restart persistence in isolation (9 checks). Public hosting remains unconfigured.
- [x] Finalise connected APK metadata, checksums and current verification report.
- [ ] Complete non-demo staff private file uploads.
- [ ] Persist vehicle identification photographs.
- [ ] Add school selection for accounts with multiple memberships.
- [ ] Implement ETA, stop proximity, geofence and route-deviation calculations.
- [ ] Verify long Android shifts, battery policies, reboot and force-stop recovery.

Current work: [offline demo and repository verification](offline-verification.md).
The [application blueprint](blueprint/Sarathy-Application-Blueprint.docx) records
the starting baseline; this checklist tracks subsequent progress. Earlier dated
checks above remain historical evidence. Current connected five-role Flutter
integration and isolated backend suites were rerun on 27 December.

Remaining implementation: complete non-demo staff file uploads, persisted vehicle photos, multi-school login selection, and ETA/proximity/deviation alerting. These require code, not just provider credentials.

External setup: Geoapify key for address search/road directions, an outgoing email account for real users, and a chosen public server/domain. No hosting account has been provisioned or charged.
