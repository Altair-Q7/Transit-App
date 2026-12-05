# Dark mode and local account onboarding

This frontend pass keeps the existing school scope and mock-data boundary. It adds no backend, database or external identity, map, notification or messaging service.

## Theme ownership

`mobile/lib/core/theme.dart` defines `AppPalette`, a theme extension containing paired foregrounds and surfaces for text, metadata, controls and semantic statuses. Use `AppPalette.of(context)` for content colours. `AppColors` remains for fixed brand colours and intentionally fixed media treatments; gold surfaces use explicit dark text, and dark photo overlays use explicit light text.

Inputs, selected chips, segmented controls, switches, radio buttons, dialogs, menus, snackbars and selection/focus indicators are themed centrally. Shared account screens, all five role workspaces, document review and the illustrated map use those roles. The map canvas also repaints when the appearance changes; labels and controls do not inherit unreadable white-on-white styles.

Dark-mode tests include measured contrast on palette foreground/background pairs and actual rendered status, input, selected-chip and map-overlay colours. Every role/page combination is traversed at 360 logical pixels and 200% text. These checks target known regressions; they are not a claim of exhaustive accessibility certification.

## Staff documents

Driver, Attendant and Fleet Manager can open their own records from My profile → My profile & documents. Driver sees licence reference/expiry as well as identity information. A renewal submission changes the record to Submitted, retains a local audit entry and requires an independent School Administrator decision. It does not verify itself.

Unreviewed activated staff have a restricted personal-account screen. Suspended staff cannot clear suspension by uploading replacements. Active crew must complete their current trip before submitting replacement records, so renewal cannot remove their trip controls mid-journey. Document references and supplied illustrations remain fictional; no file is uploaded.

## Invitation walkthrough

1. Sign in as School Administrator and invite a staff member, guardian or additional administrator.
2. Open the account's review/details card and note the displayed local invitation code and expiry.
3. Sign out and choose Activate invited account. Enter the code and its matching contact, use the demo OTP `246810`, and choose a password.
4. Staff can open their own profile/documents and submit records. A School Administrator reviews them separately before operational access.
5. A guardian still needs school-approved child relationships. An additional school administrator still needs activation by an existing administrator.

Invitations are bound to an existing local account, expire after 48 hours on the fictional scenario clock and are single use. Email case/spacing and equivalent local/+91 phone forms are normalised for matching and duplicate-contact checks. All state, passwords and invitation references reset with the demonstration process. The shared fictional scenario clock remains 23 November 2026, independent of the verification date.

`data/invitation_state.dart` owns the local invitation workflow; `features/account/` contains personal-document and restricted-profile screens. The service boundary must eventually enforce contact identity, unpredictably generated tokens, authorisation, institution membership and document/audit storage on the server.

The web app retains its existing light-only interface. Its regression tests and build are checked; no web dark-mode feature is claimed in this pass.
