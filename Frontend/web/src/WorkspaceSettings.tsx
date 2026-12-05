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
import { SettingsForm, Preferences } from "./SettingsForms";
export default function WorkspaceSettings(props: WorkspaceViewProps) {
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
      {(page === "School Settings" || page === "Platform Settings") && (
        <div className="settings-layout">
          <section className="card settings-nav">
            {(platform
              ? ["Platform baseline", "Roles & permissions", "Local demo data"]
              : [
                  "School profile",
                  "Administrators",
                  "Notifications",
                  "Operating preferences",
                  "Audit activity",
                  "Local demo data",
                ]
            ).map((t) => (
              <button
                key={t}
                className={settingsTab === t ? "selected" : ""}
                onClick={() => setSettingsTab(t)}
              >
                {t}
                <ChevronRight size={15} />
              </button>
            ))}
          </section>
          <section className="card settings-content">
            {!platform && settingsTab === "School profile" && (
              <SettingsForm state={state} change={change} />
            )}{" "}
            {!platform && settingsTab === "Administrators" && (
              <>
                <div className="section-row">
                  <div>
                    <h2>School administrators</h2>
                    <p className="muted">
                      Delegate duties while retaining school continuity.
                    </p>
                  </div>
                  <button
                    className="button primary small"
                    onClick={() => edit("admin")}
                  >
                    <Plus size={15} />
                    Invite administrator
                  </button>
                </div>
                {state.admins.map((a) => (
                  <div className="admin-row" key={a.id}>
                    <span className="avatar pale">
                      {a.name
                        .split(" ")
                        .map((x) => x[0])
                        .slice(0, 2)
                        .join("")}
                    </span>
                    <div>
                      <strong>{a.name}</strong>
                      <small>
                        {a.email} ·{" "}
                        {a.primary ? "Primary administrator" : "Administrator"}
                      </small>
                    </div>
                    <Badge>
                      {a.active
                        ? "Active"
                        : a.invited
                          ? "Invited"
                          : "Suspended"}
                    </Badge>
                    <button
                      className="button secondary small"
                      disabled={
                        (!!state.remote && !!a.invited) ||
                        (a.active &&
                          state.admins.filter((x) => x.active).length === 1)
                      }
                      onClick={() =>
                        change(
                          (d) => {
                            const admin = d.admins.find((x) => x.id === a.id)!;
                            admin.active = !admin.active;
                            admin.invited = false;
                            if (!admin.active && admin.primary) {
                              admin.primary = false;
                              d.admins.find((x) => x.active)!.primary = true;
                            }
                          },
                          a.active
                            ? "Administrator deactivated"
                            : a.invited
                              ? "Administrator invitation accepted (simulated)"
                              : "Administrator reactivated",
                          a.id,
                          "At least one active administrator retained",
                        )
                      }
                    >
                      {a.active
                        ? "Deactivate"
                        : a.invited
                          ? state.remote
                            ? "Awaiting contact verification"
                            : "Simulate invitation acceptance"
                          : "Reactivate"}
                    </button>
                    {!a.primary && a.active && (
                      <button
                        className="text-link"
                        onClick={() =>
                          change(
                            (d) =>
                              d.admins.forEach(
                                (x) => (x.primary = x.id === a.id),
                              ),
                            "Primary administrator designated",
                            a.id,
                          )
                        }
                      >
                        Make primary
                      </button>
                    )}
                  </div>
                ))}
                <div className="callout">
                  The final active administrator cannot be deactivated. Primary
                  designation supports your school's ownership model.
                </div>
              </>
            )}
            {!platform && settingsTab === "Notifications" && (
              <Preferences state={state} change={change} type="notifications" />
            )}
            {!platform && settingsTab === "Operating preferences" && (
              <Preferences state={state} change={change} type="operations" />
            )}
            {settingsTab === "Audit activity" && (
              <>
                <h2>School audit activity</h2>
                {state.audit.slice(0, 8).map((a) => (
                  <div className="timeline-item" key={a.id}>
                    <strong>{a.action}</strong>
                    <p>
                      {a.record} · {a.actor}
                    </p>
                    <small>
                      {a.time} · {a.detail}
                    </small>
                  </div>
                ))}
                <button
                  className="button secondary"
                  onClick={() => download("Audit")}
                >
                  <ArrowDownToLine size={15} />
                  Export audit
                </button>
              </>
            )}
            {(settingsTab === "Roles & permissions" ||
              (platform &&
                !["Local demo data", "Roles & permissions"].includes(
                  settingsTab,
                ))) && (
              <>
                <h2>
                  {settingsTab === "Roles & permissions"
                    ? "Role boundaries"
                    : "Platform safeguards"}
                </h2>
                <p className="muted">
                  Institution-level preferences operate within consistent
                  eligibility, privacy and accountability controls.
                </p>
                {[
                  [
                    "Platform Super Administrator",
                    "Invite, activate and suspend schools; audit school verification and compliance.",
                  ],
                  [
                    "School Administrator",
                    "Manage school records, verify staff and parent relationships, approve vehicles and resolve pending completion.",
                  ],
                  [
                    "Fleet Manager",
                    "Manage maintenance, route and trip operations within approved permissions.",
                  ],
                  [
                    "Driver / Attendant",
                    "Assigned trips, independent staff confirmations and operational updates.",
                  ],
                  [
                    "Parent / Guardian",
                    "Transportation information for explicitly approved linked children only.",
                  ],
                ].map(([r, text]) => (
                  <div className="permission-row" key={r}>
                    <ShieldCheck size={19} />
                    <div>
                      <strong>{r}</strong>
                      <p>{text}</p>
                    </div>
                  </div>
                ))}
                <div className="callout">
                  {state.remote
                    ? "Server membership and school boundaries enforce these permissions. Your account cannot act as another crew member."
                    : "This demo simulates role-scoped screens. Production authentication and enforcement require a backend."}
                </div>
              </>
            )}
            {settingsTab === "Local demo data" && (
              <>
                <h2>
                  {state.remote
                    ? "Permanent demo database"
                    : "Local demonstration data"}
                </h2>
                <p className="muted">
                  {state.remote
                    ? "St. Carlos records persist on the server and are shared between authorised web and mobile accounts. Closing the browser or restarting the app preserves your data."
                    : "This frontend stores changes in this browser only. Web and mobile demonstrations keep separate local state."}
                </p>
                <div className="callout">
                  {state.remote
                    ? "This browser cannot reset or erase the school database. Keep using the same demo accounts as development continues."
                    : "Reset restores the fictional St. Carlos scenario and deletes local changes. Download any records you want to keep first."}
                </div>
                <button
                  className="button danger-button"
                  disabled={!!state.remote}
                  onClick={() => setResetOpen(true)}
                >
                  <RotateCcw size={16} />
                  Reset local demo data
                </button>
              </>
            )}
          </section>
        </div>
      )}
    </>
  );
}
