import { schoolTime } from "./api/workspace";
import { useEffect, useState, type ReactNode } from "react";
import {
  Activity,
  ArrowDownToLine,
  ArrowRight,
  ArrowUpRight,
  Bell,
  BusFront,
  CalendarDays,
  Check,
  ChevronDown,
  ChevronRight,
  ClipboardCheck,
  Clock,
  FileCheck,
  FileText,
  Gauge,
  Home,
  Info,
  LayoutDashboard,
  LogOut,
  MapPin,
  Menu,
  MessageSquare,
  MoreHorizontal,
  Plus,
  Route as RouteIcon,
  Search,
  Settings,
  Shield,
  ShieldCheck,
  SlidersHorizontal,
  TriangleAlert,
  Users,
  Wrench,
  X,
  School as SchoolIcon,
  ChartNoAxesCombined,
  Mail,
  LockKeyhole,
  RotateCcw,
  Eye,
  Send,
  UserCheck,
  CheckCircle2,
  Wifi,
  WifiOff,
} from "lucide-react";
import {
  Badge,
  Brand,
  Empty,
  Field,
  MapView,
  MiniChart,
  Modal,
  TextLink,
} from "./components";
import { Editor, type EditorKind, type Change } from "./Editors";
import {
  initialState,
  recordAudit,
  staffEligible,
  vehicleIssues,
  tripIssues,
  csvCell,
  DEMO_DATE,
  type State,
  type Role,
  type Trip,
  type Bus,
} from "./model";
import type { WorkspaceViewProps } from "./WorkspaceView.types";
export default function SchoolPages(props: WorkspaceViewProps) {
  const {
    state,
    page,
    platform,
    stats,
    nav,
    open,
    edit,
    activeRoute,
    setActiveRoute,
    countActive,
    activeTrips,
    issues,
    pendingStaff,
    search,
    filter,
    setFilter,
    name,
    busName,
    routeName,
    matches,
    table,
    tripRows,
    fleetTable,
    toolBar,
    rowButton,
    setDetail,
    setReport,
    settingsTab,
    setSettingsTab,
    change,
    setResetOpen,
    download,
  } = props;
  return (
    <>
      {" "}
      {page === "Students & Parents" && (
        <section className="card">
          <div className="tabs">
            <button className="selected">
              Students <span>{state.students.length}</span>
            </button>
            <button onClick={() => setDetail({ kind: "parents", id: "" })}>
              Guardian relationships <span>{state.students.length + 1}</span>
            </button>
          </div>
          {toolBar("Search student, admission number or guardian…", [
            "Approved",
            "Pending Approval",
            "Invited",
            "Revoked",
          ])}
          {table(
            [
              "Student",
              "Admission / class",
              "Transportation",
              "Guardian",
              "Relationship",
              "",
            ],
            state.students
              .filter(
                (s) =>
                  matches(s.name, s.id, s.parent, s.email) &&
                  (filter === "All" || s.status === filter),
              )
              .map((s) => (
                <tr key={s.id}>
                  <td>
                    <div className="cell-identity">
                      <span className="avatar pale">
                        {s.name
                          .split(" ")
                          .map((x) => x[0])
                          .slice(0, 2)
                          .join("")}
                      </span>
                      <button
                        className="record-link"
                        onClick={() => open("student", s.id)}
                      >
                        {s.name}
                      </button>
                    </div>
                  </td>
                  <td>
                    {s.admission ?? s.id}
                    <small>{s.className}</small>
                  </td>
                  <td>
                    {routeName(s.route)}
                    <small>{s.stop}</small>
                  </td>
                  <td>
                    {s.parent}
                    <small>{s.email}</small>
                  </td>
                  <td>
                    <Badge>{s.status}</Badge>
                  </td>
                  <td>{rowButton("student", s.id)}</td>
                </tr>
              )),
          )}
          <div className="card-footnote">
            <ShieldCheck size={15} />
            Parents access only their approved linked children and
            transportation assignments.
          </div>
        </section>
      )}
      {page === "Staff Management" && (
        <>
          <div className="mini-summary">
            <span>
              <strong>{state.staff.length}</strong> staff accounts
            </span>
            <span>
              <i className="legend-dot green-bg" />
              <strong>{state.staff.filter(staffEligible).length}</strong>{" "}
              verified & eligible
            </span>
            <span>
              <i className="legend-dot amber-bg" />
              <strong>{pendingStaff}</strong> awaiting action
            </span>
            <span>
              <i className="legend-dot red-bg" />
              <strong>
                {state.staff.filter((s) => !staffEligible(s)).length}
              </strong>{" "}
              restricted
            </span>
          </div>
          <section className="card">
            {toolBar("Search by name, ID, phone or role…", [
              "Verified",
              "Submitted",
              "Under Review",
              "Rejected",
              "Suspended",
              "Not Submitted",
            ])}
            {table(
              [
                "Staff member",
                "Role",
                "Contact",
                "Verification",
                "Licence / document",
                "",
              ],
              state.staff
                .filter(
                  (s) =>
                    matches(s.name, s.id, s.email, s.phone, s.role) &&
                    (filter === "All" || s.status === filter),
                )
                .map((s) => (
                  <tr key={s.id}>
                    <td>
                      <div className="cell-identity">
                        <span className="avatar pale">
                          {s.name
                            .split(" ")
                            .map((x) => x[0])
                            .slice(0, 2)
                            .join("")}
                        </span>
                        <div>
                          <button
                            className="record-link"
                            onClick={() => open("staff", s.id)}
                          >
                            {s.name}
                          </button>
                          <small>{s.id}</small>
                        </div>
                      </div>
                    </td>
                    <td>{s.role}</td>
                    <td>
                      {s.email}
                      <small>{s.phone}</small>
                    </td>
                    <td>
                      <Badge>{s.status}</Badge>
                    </td>
                    <td>
                      {s.role === "Driver"
                        ? s.licence
                        : "Identity / employment"}
                      <small
                        className={
                          s.expiry <
                          (state.remote
                            ? schoolTime(
                                state.remote.serverTime,
                                state.remote.workspace.school.timezone,
                              ).date
                            : DEMO_DATE)
                            ? "text-danger"
                            : ""
                        }
                      >
                        Expiry: {s.expiry || "Not supplied"}
                      </small>
                    </td>
                    <td>{rowButton("staff", s.id)}</td>
                  </tr>
                )),
            )}
          </section>
        </>
      )}
      {(page === "Fleet & Vehicles" || page === "Fleet Overview") && (
        <>
          <div className="overview-stats compact">
            {[
              {
                label: "Registered vehicles",
                value: state.buses.length,
                icon: BusFront,
                tone: "yellow",
              },
              {
                label: "Operationally approved",
                value: state.buses.length - issues,
                icon: CheckCircle2,
                tone: "green",
              },
              {
                label: "Compliance restriction",
                value: issues,
                icon: Shield,
                tone: "red",
              },
              {
                label: "Active journeys",
                value: countActive,
                icon: RouteIcon,
                tone: "blue",
              },
            ].map(({ label, value, icon: Icon, tone }) => (
              <article key={label} className="stat-card">
                <div>
                  <span className="stat-label">{label}</span>
                  <strong>{value}</strong>
                </div>
                <span className={`stat-icon ${tone}`}>
                  <Icon size={22} />
                </span>
              </article>
            ))}
          </div>
          <section className="card">
            {toolBar("Search registration, model or vehicle ID…", [
              "Approved",
              "Blocked",
              "Draft",
              "Under Review",
            ])}
            {fleetTable()}
          </section>
          {platform && (
            <section className="card section-gap">
              <div className="card-heading">
                <div>
                  <h2>Trip operations</h2>
                  <p>School-owned trip records · platform oversight</p>
                </div>
              </div>
              {table(
                [
                  "Trip",
                  "Route",
                  "Time",
                  "Vehicle",
                  "Assigned staff",
                  "Lifecycle",
                  "",
                ],
                tripRows(state.trips),
              )}
            </section>
          )}
        </>
      )}
      {page === "Routes & Stops" && (
        <div className="routes-layout">
          <section className="card route-list">
            <div className="card-heading">
              <h2>
                School routes{" "}
                <span className="count">{state.routes.length}</span>
              </h2>
            </div>
            {state.routes.map((r) => (
              <button
                key={r.id}
                className={`route-choice ${activeRoute === r.id ? "selected" : ""}`}
                onClick={() => setActiveRoute(r.id)}
              >
                <span className="route-code">
                  {r.id.replace("route-", "R0")}
                </span>
                <div>
                  <strong>{r.name}</strong>
                  <small>
                    {r.stops.length} stops · {r.session}
                  </small>
                </div>
                <ChevronRight size={16} />
              </button>
            ))}
          </section>
          <section className="card">
            {(() => {
              const r =
                state.routes.find((r) => r.id === activeRoute) ??
                state.routes[0];
              if (!r) return <Empty title="Create your first route" />;
              return (
                <>
                  <div className="card-heading">
                    <div>
                      <h2>{r.name}</h2>
                      <p>
                        {r.id} · {r.session} · ordered planned stops
                      </p>
                    </div>
                    <button
                      className="button secondary small"
                      onClick={() => edit("route", r.id)}
                    >
                      <SlidersHorizontal size={15} />
                      Edit route
                    </button>
                  </div>
                  <MapView active={r.id} onSelect={setActiveRoute} />
                  <div className="route-stops">
                    {r.stops.map((s, i) => (
                      <div key={s.name}>
                        <span className="stop-number">{i + 1}</span>
                        <div>
                          <strong>{s.name}</strong>
                          <small>{s.location}</small>
                        </div>
                        <b>{s.time}</b>
                      </div>
                    ))}
                  </div>
                </>
              );
            })()}
          </section>
        </div>
      )}
      {page === "Trip Scheduling" && (
        <section className="card">
          <div className="tabs">
            <button
              className={filter === "All" ? "selected" : ""}
              onClick={() => setFilter("All")}
            >
              All trip records <span>{state.trips.length}</span>
            </button>
            <button
              className={filter === "Recurring" ? "selected" : ""}
              onClick={() => setFilter("Recurring")}
            >
              Recurring schedules
            </button>
            <button
              className={filter === "Pending Completion" ? "selected" : ""}
              onClick={() => setFilter("Pending Completion")}
            >
              Pending completion
            </button>
          </div>
          {toolBar("Search trip, vehicle, route or staff…", [
            "Scheduled",
            "Ready to Start",
            "Active",
            "Interrupted",
            "Pending Completion",
            "Completed",
            "Cancelled",
            "Recurring",
          ])}
          {table(
            [
              "Trip / schedule",
              "Route / date",
              "Departure → arrival",
              "Vehicle",
              "Driver / attendant",
              "Lifecycle",
              "",
            ],
            tripRows(
              state.trips.filter(
                (t) =>
                  matches(t.id, t.bus, routeName(t.route), name(t.driver)) &&
                  (filter === "All" ||
                    (filter === "Recurring"
                      ? t.recurring !== "Manual"
                      : t.status === filter)),
              ),
            ),
          )}
          <div className="card-footnote">
            <ShieldCheck size={15} />
            Every trip requires one eligible driver, one verified attendant and
            an approved vehicle. Conflicts block scheduling.
          </div>
        </section>
      )}
      {page === "Trip Monitoring" && (
        <>
          <div className="callout info">
            <Info size={18} />
            <span>
              {state.remote
                ? "Only location samples received from the assigned driver’s authorised device are shown. Demo simulation, stale positions and unavailable GPS are labelled separately."
                : "Frontend simulation · bus locations are illustrative. Active-trip status controls the simulated tracking display."}
            </span>
          </div>
          <div className="monitor-layout">
            <section className="card">
              <div className="card-heading">
                <h2>Bus location overview</h2>
                <span className="inline-live">
                  <i />
                  {countActive} active trips
                </span>
              </div>
              <MapView
                active={activeRoute}
                onSelect={setActiveRoute}
                stale={activeTrips.some((t) => !t.connected)}
              />
              <div className="map-footer">
                <span>
                  <i className="legend-dot green-bg" />
                  {state.remote
                    ? "Recent device position"
                    : "Connected simulation"}
                </span>
                <span>
                  <i className="legend-dot amber-bg" />
                  Last known location
                </span>
              </div>
            </section>
            <section className="card">
              <div className="card-heading">
                <h2>Active trips</h2>
              </div>
              {activeTrips.length ? (
                activeTrips.map((t) => (
                  <button
                    className={`tracking-trip ${activeRoute === t.route ? "selected" : ""}`}
                    onClick={() => {
                      setActiveRoute(t.route);
                      open("trip", t.id);
                    }}
                    key={t.id}
                  >
                    <div className="section-row">
                      <strong>{routeName(t.route)}</strong>
                      <Badge>{t.operational}</Badge>
                    </div>
                    <p>
                      {t.bus} · {busName(t.bus)}
                    </p>
                    <div>
                      <span>
                        {t.connected ? (
                          <Wifi size={14} />
                        ) : (
                          <WifiOff size={14} />
                        )}
                      </span>
                      <span>
                        {state.remote
                          ? (() => {
                              const s = state.remote.workspace.tracking.find(
                                (x: any) => x.tripId === t.id,
                              );
                              return !s || s.connection === "unavailable"
                                ? "No GPS position received"
                                : `${s.source === "demo" ? "Demo simulation" : "Device GPS"} · ${s.stale ? "Last known" : "Recent"} · ${s.capturedAt ? new Date(s.capturedAt).toLocaleTimeString("en-IN") : ""}`;
                            })()
                          : t.connected
                            ? "Simulated position · 07:42"
                            : "Connection lost · last position 07:38"}
                      </span>
                    </div>
                    <small>
                      {state.remote
                        ? `Scheduled arrival ${t.arrival} · live ETA unavailable`
                        : `Estimated arrival ${t.arrival} · illustrative estimate`}
                    </small>
                    <span className="text-link">
                      Trip details <ArrowUpRight size={14} />
                    </span>
                  </button>
                ))
              ) : (
                <Empty
                  title="No active trips"
                  text="Location sharing begins only after a trip starts."
                />
              )}
            </section>
          </div>
        </>
      )}
      {page === "Maintenance" && (
        <>
          <div className="mini-summary">
            <span>
              <Wrench size={17} />
              <strong>
                {state.records.filter((x) => x.type === "Service").length}
              </strong>{" "}
              service records
            </span>
            <span>
              <Gauge size={17} />
              <strong>
                {state.records.filter((x) => x.type === "Fuel").length}
              </strong>{" "}
              fuel entries
            </span>
            <span>
              <ClipboardCheck size={17} />
              <strong>
                {state.records.filter((x) => x.type === "Inspection").length}
              </strong>{" "}
              inspections
            </span>
          </div>
          <section className="card">
            {toolBar("Search vehicle, work detail or record…", [
              "Service",
              "Repair",
              "Fuel",
              "Odometer",
              "Inspection",
            ])}
            {table(
              [
                "Record",
                "Vehicle",
                "Date",
                "Details",
                "Odometer",
                "Status",
                "",
              ],
              state.records
                .filter(
                  (r) =>
                    matches(r.id, r.bus, r.detail, r.type) &&
                    (filter === "All" || r.type === filter),
                )
                .map((r) => (
                  <tr key={r.id}>
                    <td>
                      <button
                        className="record-link"
                        onClick={() => open("record", r.id)}
                      >
                        {r.type}
                      </button>
                      <small>{r.id}</small>
                    </td>
                    <td>
                      {r.bus}
                      <small>{busName(r.bus)}</small>
                    </td>
                    <td>{r.date}</td>
                    <td className="wrap-cell">
                      {r.detail}
                      {r.type === "Fuel" && (
                        <small>
                          {r.quantity} litres · ₹{r.cost} · manual entry
                        </small>
                      )}
                    </td>
                    <td>{r.odometer.toLocaleString()} km</td>
                    <td>
                      <Badge>{r.status}</Badge>
                    </td>
                    <td>{rowButton("record", r.id)}</td>
                  </tr>
                )),
            )}
          </section>
        </>
      )}
      {page === "Announcements" && (
        <section className="card">
          <div className="tabs">
            {["All", "Published", "Draft", "Withdrawn"].map((x) => (
              <button
                className={filter === x ? "selected" : ""}
                key={x}
                onClick={() => setFilter(x)}
              >
                {x}
                <span>
                  {
                    state.notices.filter((n) => x === "All" || n.status === x)
                      .length
                  }
                </span>
              </button>
            ))}
          </div>
          {toolBar("Search announcement title or message…")}
          {table(
            ["Announcement", "Parent audience", "Last updated", "Status", ""],
            state.notices
              .filter(
                (n) =>
                  matches(n.title, n.message) &&
                  (filter === "All" || n.status === filter),
              )
              .map((n) => (
                <tr key={n.id}>
                  <td>
                    <button
                      className="record-link"
                      onClick={() => open("notice", n.id)}
                    >
                      {n.title}
                    </button>
                    <small>{n.id}</small>
                  </td>
                  <td>
                    {n.audience === "All approved parents"
                      ? n.audience
                      : routeName(n.audience)}
                  </td>
                  <td>{n.time}</td>
                  <td>
                    <Badge>{n.status}</Badge>
                  </td>
                  <td>{rowButton("notice", n.id)}</td>
                </tr>
              )),
          )}
        </section>
      )}
      {page === "Incidents & Reports" && (
        <section className="card">
          <div className="tabs">
            <button
              className={filter === "All" ? "selected" : ""}
              onClick={() => setFilter("All")}
            >
              All incidents <span>{state.incidents.length}</span>
            </button>
            <button onClick={() => setReport(true)}>
              Operational reports <ArrowUpRight size={14} />
            </button>
          </div>
          {toolBar("Search incident, description or vehicle…", [
            "Open",
            "In Progress",
            "Resolved",
          ])}
          {table(
            [
              "Incident / timestamp",
              "Vehicle / trip",
              "Category",
              "Description",
              "Status",
              "Owner",
              "",
            ],
            state.incidents
              .filter(
                (i) =>
                  matches(i.id, i.category, i.description, i.bus) &&
                  (filter === "All" || i.status === filter),
              )
              .map((i) => (
                <tr key={i.id}>
                  <td>
                    <button
                      className="record-link"
                      onClick={() => open("incident", i.id)}
                    >
                      {i.id}
                    </button>
                    <small>{i.time}</small>
                  </td>
                  <td>
                    {i.bus}
                    <small>{i.trip}</small>
                  </td>
                  <td>{i.category}</td>
                  <td className="wrap-cell">{i.description}</td>
                  <td>
                    <Badge>{i.status}</Badge>
                  </td>
                  <td>{i.owner}</td>
                  <td>{rowButton("incident", i.id)}</td>
                </tr>
              )),
          )}
        </section>
      )}
    </>
  );
}
