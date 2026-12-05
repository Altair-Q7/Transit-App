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
export default function DashboardPage(props: WorkspaceViewProps) {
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
      {page === "Dashboard" && (
        <>
          <div className="overview-stats">
            {stats.map(({ label, value, sub, icon: Icon, tone }) => (
              <article className="stat-card" key={label}>
                <div>
                  <span className="stat-label">{label}</span>
                  <strong>{value}</strong>
                  <small>{sub}</small>
                </div>
                <span className={`stat-icon ${tone}`}>
                  <Icon size={23} />
                </span>
              </article>
            ))}
          </div>
          <div className="dashboard-grid">
            <section className="card map-card">
              <div className="card-heading">
                <div>
                  <h2>
                    {platform ? "Fleet activity" : "Your fleet on the move"}{" "}
                    <span className="inline-live">
                      <i />
                      {countActive} active
                    </span>
                  </h2>
                  <p>
                    {state.remote
                      ? "Received GPS samples and school trip status"
                      : "Bus locations and trip status · demonstration"}
                  </p>
                </div>
                <TextLink
                  onClick={() =>
                    nav(platform ? "Fleet Overview" : "Trip Monitoring")
                  }
                >
                  View monitoring
                </TextLink>
              </div>
              <MapView
                active={activeRoute}
                onSelect={setActiveRoute}
                stale={activeTrips.some((t) => !t.connected)}
              />
              <div className="map-footer">
                <span>
                  <i className="legend-dot green-bg" />
                  On schedule
                </span>
                <span>
                  <i className="legend-dot amber-bg" />
                  Last known position
                </span>
                <span className="push-right">
                  <ShieldCheck size={13} />
                  Trip-scoped visibility
                </span>
              </div>
            </section>
            <section className="card attention-card">
              <div className="card-heading">
                <div>
                  <h2>
                    Needs your attention{" "}
                    <span className="number-badge">
                      {issues +
                        state.incidents.filter((i) => i.status === "Open")
                          .length}
                    </span>
                  </h2>
                  <p>A little follow-up makes a big difference.</p>
                </div>
              </div>
              {state.remote ? (
                <>
                  {state.buses
                    .filter(
                      (b) =>
                        b.status !== "Approved" ||
                        vehicleIssues(b, state.config.mandatoryDocs).length,
                    )
                    .slice(0, 1)
                    .map((b) => (
                      <button
                        key={b.id}
                        className="attention-item"
                        onClick={() => open("bus", b.id)}
                      >
                        <span className="attention-icon red">
                          <FileCheck size={20} />
                        </span>
                        <div>
                          <strong>Vehicle readiness needs review</strong>
                          <p>
                            {b.reg} · {b.status}
                          </p>
                          <span className="tiny-status danger-text">
                            Review documents and crew eligibility
                          </span>
                        </div>
                        <ChevronRight size={17} />
                      </button>
                    ))}
                  {state.staff
                    .filter((s) => s.status !== "Verified")
                    .slice(0, 1)
                    .map((s) => (
                      <button
                        key={s.id}
                        className="attention-item"
                        onClick={() => open("staff", s.id)}
                      >
                        <span className="attention-icon amber">
                          <Shield size={20} />
                        </span>
                        <div>
                          <strong>Staff verification needs review</strong>
                          <p>
                            {s.name} · {s.role}
                          </p>
                          <span className="tiny-status">{s.status}</span>
                        </div>
                        <ChevronRight size={17} />
                      </button>
                    ))}
                  {!issues &&
                    !state.staff.some((s) => s.status !== "Verified") && (
                      <p className="muted">No pending readiness reviews.</p>
                    )}
                </>
              ) : (
                <>
                  {" "}
                  <button
                    className="attention-item"
                    onClick={() => open("bus", "bus-3")}
                  >
                    <span className="attention-icon red">
                      <FileCheck size={20} />
                    </span>
                    <div>
                      <strong>Vehicle document expired</strong>
                      <p>Bus 03 · Insurance</p>
                      <span className="tiny-status danger-text">
                        Operational access blocked
                      </span>
                    </div>
                    <ChevronRight size={17} />
                  </button>
                  <button
                    className="attention-item"
                    onClick={() => open("staff", "driver-3")}
                  >
                    <span className="attention-icon amber">
                      <Shield size={20} />
                    </span>
                    <div>
                      <strong>Driving licence renewal</strong>
                      <p>Bilal Mohammed · Driver</p>
                      <span className="tiny-status">
                        School verification needed
                      </span>
                    </div>
                    <ChevronRight size={17} />
                  </button>
                </>
              )}
              {state.incidents
                .filter((i) => i.status === "Open")
                .slice(0, 1)
                .map((i) => (
                  <button
                    className="attention-item"
                    key={i.id}
                    onClick={() => open("incident", i.id)}
                  >
                    <span className="attention-icon blue">
                      <TriangleAlert size={20} />
                    </span>
                    <div>
                      <strong>{i.category}</strong>
                      <p>
                        {i.bus} · {i.id}
                      </p>
                      <span className="tiny-status">
                        Parent update recorded
                      </span>
                    </div>
                    <ChevronRight size={17} />
                  </button>
                ))}
              <div className="attention-tip">
                <ShieldCheck size={19} />
                <span>
                  Eligibility checks help keep every journey accountable.
                </span>
              </div>
            </section>
            <section className="card trips-card">
              <div className="card-heading">
                <div>
                  <h2>
                    Today's trips{" "}
                    <span className="muted count">
                      {
                        state.trips.filter(
                          (t) =>
                            t.date ===
                            (state.remote
                              ? schoolTime(
                                  state.remote.serverTime,
                                  state.remote.workspace.school.timezone,
                                ).date
                              : DEMO_DATE),
                        ).length
                      }
                    </span>
                  </h2>
                  <p>
                    {state.remote
                      ? new Date(state.remote.serverTime).toLocaleDateString(
                          "en-IN",
                          {
                            day: "numeric",
                            month: "long",
                            weekday: "long",
                            timeZone: state.remote.workspace.school.timezone,
                          },
                        )
                      : "Monday, 23 November"}{" "}
                    · all sessions
                  </p>
                </div>
                <TextLink
                  onClick={() =>
                    nav(platform ? "Fleet Overview" : "Trip Scheduling")
                  }
                >
                  View all trips
                </TextLink>
              </div>
              {table(
                [
                  "Trip / schedule",
                  "Route",
                  "Departure → arrival",
                  "Vehicle",
                  "Driver / attendant",
                  "Status",
                  "",
                ],
                tripRows(
                  state.trips
                    .filter(
                      (t) =>
                        t.date ===
                        (state.remote
                          ? schoolTime(
                              state.remote.serverTime,
                              state.remote.workspace.school.timezone,
                            ).date
                          : DEMO_DATE),
                    )
                    .slice(0, 4),
                ),
              )}
            </section>
            <section className="card readiness-card">
              <div className="card-heading">
                <div>
                  <h2>Fleet readiness</h2>
                  <p>Operationally approved vehicles</p>
                </div>
                <BusFront size={21} />
              </div>
              <div className="readiness-content">
                <div
                  className="donut"
                  style={
                    {
                      "--percent": `${((state.buses.length - issues) / (state.buses.length || 1)) * 100}%`,
                    } as any
                  }
                >
                  <div>
                    <strong>
                      {state.buses.length - issues}
                      <span>/{state.buses.length}</span>
                    </strong>
                    <small>ready to go</small>
                  </div>
                </div>
                <div>
                  <p>
                    <i className="legend-dot green-bg" />
                    <span>Approved</span>
                    <strong>{state.buses.length - issues}</strong>
                  </p>
                  <p>
                    <i className="legend-dot red-bg" />
                    <span>Restricted</span>
                    <strong>{issues}</strong>
                  </p>
                  <TextLink
                    onClick={() =>
                      nav(platform ? "Fleet Overview" : "Fleet & Vehicles")
                    }
                  >
                    Review fleet
                  </TextLink>
                </div>
              </div>
              <div className="service-note">
                <Wrench size={17} />
                <span>
                  {state.remote
                    ? (() => {
                        const service = state.records.find(
                          (r) => r.status === "Scheduled",
                        );
                        return service
                          ? `${service.bus} · ${service.type} due ${service.date}`
                          : "No scheduled maintenance records";
                      })()
                    : "Bus 02 · routine service due 25 Nov"}
                </span>
                <ChevronRight size={15} />
              </div>
            </section>
            <section className="card notices-card">
              <div className="card-heading">
                <div>
                  <h2>
                    {platform
                      ? "Recent platform activity"
                      : "School announcements"}
                  </h2>
                  <p>
                    {platform
                      ? "The latest recorded actions"
                      : "Updates for your parent community"}
                  </p>
                </div>
                <TextLink
                  onClick={() => nav(platform ? "Audit Logs" : "Announcements")}
                >
                  View all
                </TextLink>
              </div>
              {platform
                ? state.audit.slice(0, 3).map((a) => (
                    <div className="feed-item" key={a.id}>
                      <span className="feed-icon">
                        <Activity size={17} />
                      </span>
                      <div>
                        <strong>{a.action}</strong>
                        <p>
                          {a.record} · {a.actor}
                        </p>
                        <small>{a.time}</small>
                      </div>
                    </div>
                  ))
                : state.notices.slice(0, 2).map((n) => (
                    <button
                      className="feed-item"
                      key={n.id}
                      onClick={() => open("notice", n.id)}
                    >
                      <span className="feed-icon">
                        <MessageSquare size={17} />
                      </span>
                      <div>
                        <strong>{n.title}</strong>
                        <p>
                          {n.audience} · {n.time}
                        </p>
                        <Badge>{n.status}</Badge>
                      </div>
                      <ChevronRight size={17} />
                    </button>
                  ))}
            </section>
          </div>
        </>
      )}
    </>
  );
}
