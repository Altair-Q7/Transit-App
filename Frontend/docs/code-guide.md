# Finding your way around the code

Start with one workflow, such as a driver confirming presence. Follow the button into its state method, then read the model fields that method changes. You do not need to understand the whole application first.

## Flutter

`mobile/lib/main.dart` starts the app. `app.dart` selects the signed-out screen or the selected role's workspace. `core/theme.dart` defines the shared semantic `AppPalette`, light/dark typography and control themes. Use its paired text/surface roles instead of fixed colours on theme-controlled backgrounds.

`data/models.dart` describes vehicles, people, routes, trips, documents and audit entries. `data/app_state.dart` owns the fictional records and the trip, scheduling and maintenance rules. Its `school_admin_state.dart` part groups the school administration rules so that the two areas can share the same local records without duplicating them.

The feature folders contain screens:

- `features/auth/`: welcome, role/account selection, password, local OTP and invitation/recovery screens. Local invitation acceptance is bound to the school-created account in `data/invitation_state.dart`.
- `features/account/`: own staff documents/renewal and restricted personal access while school verification is pending.
- `features/school_admin/`: school overview, people and relationships, vehicle registration/review, announcements, routes, settings and audit.
- `features/manager/`: fleet, compliance, maintenance, scheduling, incidents and route information. Related screens are split into Dart part files.
- `features/trip_roles/`: Driver, Attendant and Parent workspaces; local illustrated route map and trip interactions.
- `shared/`: reusable workspace shell, layout, controls, profile, notifications, preferences and help. `workspace_scaffold.dart` supplies the website-style drawer/sidebar and page header; `workspace_scope.dart` lets primary content embed once while pushed forms retain their app bars.

Screens collect input and display errors returned by state methods. A successful local mutation notifies listening widgets so they redraw. This makes independent staff confirmations survive switching demo accounts while the app process remains open.

For example, `confirmPresence` checks the selected staff member against the trip assignment before changing that person's confirmation flag. `startTrip` checks both confirmations and assignment eligibility. Read the corresponding tests in `state_test.dart` and `trip_roles_test.dart` alongside those methods.

## React and TypeScript

`web/src/main.tsx` mounts `App.tsx`. The app owns local state, navigation and dialog selection. `model.ts` defines the TypeScript records, fixture adapter and eligibility/scheduling helpers. The fictional scenario is copied from `shared/demo-scenario.json`.

`AuthScreen.tsx` handles local login. `DashboardPage.tsx`, `SchoolPages.tsx` and `PlatformPages.tsx` render the workspace pages. `Editors.tsx` contains the create/edit forms and vehicle wizard. `RecordDetails.tsx` contains record reviews and workflow actions. Settings are grouped in `WorkspaceSettings.tsx` and `SettingsForms.tsx`. `components.tsx` supplies reusable controls and accessible dialogs; `styles.css` defines the responsive visual system.

The web app stores its fictional workspace in browser local storage. Its session role uses session storage. Those values are demonstration convenience, not authenticated sessions. The Node-compatible test wrapper in `web/scripts/test.mjs` makes Vitest use jsdom's browser storage rather than Node's unrelated host storage.

## Shared navigation structure

School Administrator's 11 primary pages follow the website's order and labels exactly. Their destinations are declared in `features/school_admin/school_admin_screen.dart`. Its dashboard content is in `school_dashboard.dart`, and it shares the existing people, fleet and communication modules.

Fleet Manager uses the same shell with its permitted pages. Driver, Attendant and Parent menus are selected by role in `features/trip_roles/role_screens.dart`. Changing a menu does not change access rules in the local state. The Attendant has no monitoring destination; Parent cannot create student links or operational reports.

On phones the menu opens with the top-left navigation button. At widths of 1000 logical pixels or more it stays beside the content, like the web sidebar. Primary page selection returns to the shared workspace; pushed details and forms use Android back navigation. Back from a non-dashboard primary page returns to Dashboard.

## Making a small change

1. Locate the relevant screen text with `rg "screen text" Frontend`.
2. Read the screen's state call and model fields before editing.
3. Change the smallest shared method or component that owns the behavior.
4. Run the relevant tests, then the normal analysis/build checks listed in the README.
5. Try the workflow in the app. A successful build alone does not verify a form or navigation flow.

Future backend work should replace the local state boundary with authenticated services. The server will need its own permission, institution, eligibility and audit checks. Keep widgets/components focused on presentation so that transition does not require rewriting every screen.
