# Sarathy testing release

Updated 15 November 2026. This work builds on the working three-folder app and keeps passenger browsing anonymous. The test fleet has one operator and two crew accounts.

## Useful app references

| Reference | Pattern adapted for Sarathy |
|---|---|
| [OneBusAway](https://opentransitsoftwarefoundation.org/onebusaway/software) | Arrivals at a selected stop, favourite stops, clear service alerts and a map/list relationship |
| [Transit](https://transitapp.com/faqs-en) | A focused nearby view, readable arrival information and quick access to saved places |
| [Citymapper](https://citymapper.com/news/2262/step-free-routing) | Compare useful journey options and make accessibility a visible consideration when verified data exists |
| Where Is My Train | A journey-oriented view with the bus, direction and next stops together; this is a design reference, not a source of Sarathy's bus data |

Sarathy keeps its own branding, layouts, source code and operator data. OneBusAway is the open-source reference. The others are interaction references; their proprietary code and assets are not included.

## Passenger experience

- Browse as a guest.
- See nearby stops or search manually if location access is unavailable.
- Compare direct journeys using actual ordered stops in the fleet's routes.
- Open stop arrivals, save stops and follow a bus on a real MapLibre map.
- Recognize fresh, stale, unavailable, sample and cached information.
- Read verified service disruptions and retain useful stop/route information offline.

## Crew experience

- Sign in with an operator-provided account and choose a bus/route in that fleet.
- Grant location access before starting a trip.
- Share GPS during the active trip, with foreground location support on Android.
- Preserve pending GPS with original capture times and stable event IDs.
- Resume an existing trip after signing in again; end it explicitly.
- Report traffic, breakdowns and emergencies to the operator.

## Operator experience

- See fleet status, active trips and incident work.
- Create and update buses, ordered routes/stops, and crew accounts.
- Verify a report before it becomes public, then resolve the work when service recovers.

## Boundaries of this testing release

Journey search compares direct routes in Sarathy's verified/seeded fleet. It does not invent national bus timetables or promise transfer planning without the relevant data. The sample Kerala routes are clearly marked and need operator verification for a real service.

The Render configuration requests only free resources. It is for a temporary test deployment, with cold starts and a 30-day free database lifetime. This is separate from app-store release, verified field tracking and a long-term production operating plan.
