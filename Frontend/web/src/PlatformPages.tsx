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
export default function PlatformPages(props: WorkspaceViewProps) {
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
      {page === "Schools" && (
        <section className="card">
          {toolBar("Search school name, ID or region…", [
            "Active",
            "Invited",
            "Onboarding Complete",
            "Suspended",
          ])}
          {table(
            [
              "School organisation",
              "School ID",
              "Primary administrator",
              "Location",
              "Status",
              "",
            ],
            state.schools
              .filter(
                (s) =>
                  matches(s.name, s.id, s.city) &&
                  (filter === "All" || s.status === filter),
              )
              .map((s) => (
                <tr key={s.id}>
                  <td>
                    <div className="cell-identity">
                      <span className="table-icon">
                        <SchoolIcon size={21} />
                      </span>
                      <button
                        className="record-link"
                        onClick={() => open("school", s.id)}
                      >
                        {s.name}
                      </button>
                    </div>
                  </td>
                  <td>{s.id}</td>
                  <td>
                    {s.contact}
                    <small>{s.email}</small>
                  </td>
                  <td>{s.city}</td>
                  <td>
                    <Badge>{s.status}</Badge>
                  </td>
                  <td>{rowButton("school", s.id)}</td>
                </tr>
              )),
          )}
        </section>
      )}
      {page === "User Management" && (
        <section className="card">
          {toolBar("Search user, role or email…", [
            "Verified",
            "Suspended",
            "Submitted",
            "Under Review",
          ])}
          {table(
            ["User", "Role", "School", "Account status", "Review", ""],
            [
              ...state.admins.map((a) => ({
                id: a.id,
                name: a.name,
                role: a.primary
                  ? "Primary School Administrator"
                  : "School Administrator",
                email: a.email,
                status: a.active ? "Verified" : "Suspended",
              })),
              ...state.staff,
            ]
              .filter(
                (u) =>
                  matches(u.name, u.role, u.email) &&
                  (filter === "All" || u.status === filter),
              )
              .map((u) => (
                <tr key={u.id}>
                  <td>
                    {u.name}
                    <small>{u.email}</small>
                  </td>
                  <td>{u.role}</td>
                  <td>St. Carlos Higher Secondary School</td>
                  <td>
                    <Badge>{u.status}</Badge>
                  </td>
                  <td>School-managed verification</td>
                  <td>
                    {u.id.startsWith("admin") ? null : rowButton("staff", u.id)}
                  </td>
                </tr>
              )),
          )}
          <div className="card-footnote">
            <Shield size={15} />
            School administrators manage routine staff verification. Platform
            access provides review and audit.
          </div>
        </section>
      )}
      {page === "Approvals & Review" && (
        <>
          <section className="card">
            <div className="card-heading">
              <div>
                <h2>School onboarding</h2>
                <p>
                  Activation requires completed administrator contact
                  verification and school profile.
                </p>
              </div>
            </div>
            {state.schools.filter(
              (s) => s.status !== "Active" && s.status !== "Suspended",
            ).length ? (
              table(
                ["Organisation", "Administrator", "Onboarding", ""],
                state.schools
                  .filter(
                    (s) => s.status !== "Active" && s.status !== "Suspended",
                  )
                  .map((s) => (
                    <tr key={s.id}>
                      <td>
                        {s.name}
                        <small>{s.id}</small>
                      </td>
                      <td>
                        {s.contact}
                        <small>{s.email}</small>
                      </td>
                      <td>
                        <Badge>{s.status}</Badge>
                      </td>
                      <td>
                        <button
                          className="button secondary small"
                          onClick={() => open("school", s.id)}
                        >
                          Review
                        </button>
                      </td>
                    </tr>
                  )),
              )
            ) : (
              <Empty
                title="School onboarding is up to date"
                text="New invitations will appear here for review."
              />
            )}
          </section>
          <section className="card section-gap">
            <div className="card-heading">
              <div>
                <h2>Compliance review</h2>
                <p>
                  School-level decisions and escalated restrictions · audit
                  access
                </p>
              </div>
            </div>
            {fleetTable(
              state.buses.filter(
                (b) => vehicleIssues(b, state.config.mandatoryDocs).length > 0,
              ),
            )}
            <div className="card-footnote">
              <ShieldCheck size={15} />
              Final vehicle operational approval and routine staff verification
              belong to the School Administrator.
            </div>
          </section>
        </>
      )}
      {(page === "Platform Analytics" || page === "Reports") && (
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
          {page === "Platform Analytics" && (
            <section className="card">
              <div className="card-heading">
                <div>
                  <h2>Trip activity</h2>
                  <p>
                    Illustrative seven-day trend · sample visualization, not
                    calculated telemetry
                  </p>
                </div>
                <Badge>Sample data</Badge>
              </div>
              <MiniChart />
            </section>
          )}
          <div className="report-grid section-gap">
            {[
              [
                "Trips",
                "Trip operations",
                "Schedules, assignments and lifecycle status.",
              ],
              [
                "Fleet",
                "Fleet & compliance",
                "Vehicle approval and document status.",
              ],
              [
                "Maintenance",
                "Maintenance & fuel",
                "Manually recorded service, fuel and inspection entries.",
              ],
              [
                "Audit",
                "Accountability trail",
                "Actors, changes, reasons and timestamps.",
              ],
            ].map(([kind, title, text]) => (
              <section className="card report-card" key={kind}>
                <span className="stat-icon yellow">
                  <FileText size={23} />
                </span>
                <h2>{title}</h2>
                <p>{text}</p>
                <button
                  className="button secondary"
                  onClick={() => download(kind)}
                >
                  <ArrowDownToLine size={16} />
                  Download CSV
                </button>
              </section>
            ))}
          </div>
        </>
      )}
      {page === "Audit Logs" && (
        <section className="card">
          {toolBar("Search actor, action, affected record…")}
          {table(
            [
              "Action",
              "Actor",
              "Affected record",
              "Timestamp",
              "Change / reason",
            ],
            state.audit
              .filter((a) => matches(a.action, a.actor, a.record, a.detail))
              .map((a) => (
                <tr key={a.id}>
                  <td>
                    <span className="audit-dot" />
                    {a.action}
                  </td>
                  <td>{a.actor}</td>
                  <td>{a.record}</td>
                  <td>{a.time}</td>
                  <td className="wrap-cell">
                    {a.detail || "Recorded local change"}
                  </td>
                </tr>
              )),
          )}
          <div className="card-footnote">
            <ShieldCheck size={15} />
            Local demonstration audit entries are appended with every
            significant action. Browser storage is editable and is not a
            production audit service.
          </div>
        </section>
      )}
    </>
  );
}
