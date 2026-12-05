# Website and Android workspace alignment

The Android app now uses the website's workspace hierarchy. Primary navigation is a charcoal drawer on phones and a persistent sidebar at widths of 1000 logical pixels or more. A gold selection identifies the current page. School identity, role, breadcrumbs, page headings, notifications, profile and sign-out use the same shared shell across all five mobile roles.

## School Administrator

The page labels and order match the website:

| Website / Android section | Native content |
|---|---|
| Dashboard | Current statistics, fleet illustration, attention items, today's trips, readiness and announcements |
| Students & Parents | Student assignments and school-approved guardian relationships |
| Staff Management | Invitations, submitted records, verification/rejection and suspension |
| Fleet & Vehicles | Registration drafts, five-stage wizard, document review and operational approval |
| Routes & Stops | Ordered stops, planned times and route changes |
| Trip Scheduling | Independent trip records, recurring schedules and pending completion resolution |
| Trip Monitoring | Active trips, last known samples and local offline simulation |
| Maintenance | Read-only manual service, fuel and inspection history |
| Announcements | School/route notices, updates and withdrawal |
| Incidents & Reports | Operational reports and recorded follow-up |
| School Settings | Profile, administrator continuity, institution checklist and audit activity |

The former People tab is split into the two website destinations. Scheduling and monitoring are separate primary pages. Audit history remains accessible from School Settings. Existing forms and review workflows are reused; they open as detail routes and return to the selected workspace page.

## Other mobile roles

Fleet Manager uses the same workspace layout with Dashboard, Fleet & Vehicles, Routes & Stops, Trip Scheduling, Trip Monitoring, Maintenance, Announcements, Incidents & Reports, Documents & Compliance and Staff Directory. Its directory and announcements remain read-only; school approval controls remain with School Administrator.

Driver, Attendant and Parent use compact role-specific menus in the same shell. Driver retains only assigned trips and vehicles. Attendant has Safety & Care and assigned-trip reporting, with no live monitoring destination. Parent has approved children, their trip history, relevant monitoring and announcements; it cannot create student links or operational incident reports.

## Implementation

`mobile/lib/shared/workspace_scaffold.dart` provides the common shell and navigation model. `workspace_scope.dart` marks embedded primary content so pages render once under the workspace heading. Detail routes live outside that scope and retain their own app bars. Android back from a non-dashboard primary page returns to Dashboard.

`features/school_admin/school_admin_screen.dart` declares the matching school destinations; `school_dashboard.dart` contains the website-style dashboard. Manager and trip-role libraries select their own permitted content. Domain state and permission rules remain in `data/`.

This change retains local mock data and schematic maps. It adds no backend or external service integration. See `verification.md` for the checks actually run.
