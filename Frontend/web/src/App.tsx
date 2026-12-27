import { ApiClient, API_BASE } from "./api/client";
import { adaptWorkspace, emptyConnectedState } from "./api/workspace";
import { saveChange } from "./api/commands";
import { BackendContext } from "./api/context";
import DashboardPage from "./DashboardPage";
import SchoolPages from "./SchoolPages";
import PlatformPages from "./PlatformPages";
import WorkspaceSettings from "./WorkspaceSettings";
import Detail from "./RecordDetails";
import Login from "./AuthScreen";
import OfflineDemoBanner from "./OfflineDemoBanner";
import { DEMO_STORAGE, DEMO_ROLE_STORAGE, demoRecoveryKey, parseDemoState, readDemoRole, readDemoState, writeDemoState } from "./offline-demo";
import { useEffect, useState, useRef, type ReactNode } from "react";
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
const defaultApi = API_BASE ? new ApiClient(API_BASE) : null;
const menuSchool = [
  ["Dashboard", LayoutDashboard],
  ["Students & Parents", Users],
  ["Staff Management", UserCheck],
  ["Fleet & Vehicles", BusFront],
  ["Routes & Stops", RouteIcon],
  ["Trip Scheduling", CalendarDays],
  ["Trip Monitoring", MapPin],
  ["Maintenance", Wrench],
  ["Announcements", MessageSquare],
  ["Incidents & Reports", TriangleAlert],
  ["School Settings", Settings],
] as const;
const menuPlatform = [
  ["Dashboard", LayoutDashboard],
  ["Schools", SchoolIcon],
  ["User Management", Users],
  ["Approvals & Review", ClipboardCheck],
  ["Fleet Overview", BusFront],
  ["Platform Analytics", ChartNoAxesCombined],
  ["Reports", FileText],
  ["Audit Logs", ShieldCheck],
  ["Platform Settings", Settings],
] as const;
function readState() {
  return readDemoState() ?? initialState();
}
const subtitles: Record<string, string> = {
  Dashboard: "Your school transportation, at a glance.",
  "Students & Parents":
    "Student transportation assignments and approved guardian relationships.",
  "Staff Management": "Manage your team, invitations and verification records.",
  "Fleet & Vehicles": "A clear view of your fleet and operational readiness.",
  "Routes & Stops":
    "Plan routes, order stops and manage transportation assignments.",
  "Trip Scheduling": "Plan daily journeys with the right vehicle and team.",
  "Trip Monitoring": "Monitor active trips and last known bus locations.",
  Maintenance: "Keep your fleet ready for every journey.",
  Announcements: "Keep approved parents informed about school transportation.",
  "Incidents & Reports":
    "Coordinate operational follow-up and parent communication.",
  "School Settings":
    "Your school profile, administrators and local operating preferences.",
  Schools: "Manage invitation-based onboarding and school access.",
  "User Management":
    "Role assignments and account status across the demonstration platform.",
  "Approvals & Review":
    "Review school onboarding and escalated compliance records.",
  "Fleet Overview":
    "A platform view of school fleet compliance and trip activity.",
  "Platform Analytics":
    "A transparent snapshot of the fictional demonstration dataset.",
  Reports: "Download local operational records for review.",
  "Audit Logs":
    "Recorded actions, decisions and changes in this local demonstration.",
  "Platform Settings":
    "Platform safeguards and configurable demonstration defaults.",
};
export default function App({
  api = defaultApi,
}: { api?: ApiClient | null } = {}) {
  const [state, setState] = useState<State>(() =>
    api ? emptyConnectedState() : readState(),
  );
  const [role, setRole] = useState<Role | null>(() =>
    api ? null : readDemoRole(),
  );
  const [demoSaved, setDemoSaved] = useState(true);
  const [demoRecovery, setDemoRecovery] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [invitation, setInvitation] = useState<Record<string, any> | null>(
    null,
  );
  const [connecting, setConnecting] = useState(!!api?.canRestore);
  const [connectionError, setConnectionError] = useState("");
  const pending = useRef(false);
  const stateRef = useRef(state);
  stateRef.current = state;
  const acceptLogin = async (r: Role) => {
    if (api) {
      setState(adaptWorkspace(await api.workspace()));
    }
    setRole(r);
  };
  useEffect(() => {
    if (!api?.canRestore) return;
    let alive = true;
    api
      .restore()
      .then(async (session) => {
        const workspace = await api.workspace();
        if (alive) {
          setState(adaptWorkspace(workspace));
          setRole(
            session.user.role === "superAdmin"
              ? "Platform Super Administrator"
              : "School Administrator",
          );
        }
      })
      .catch((e) => {
        if (alive) setConnectionError(e.message);
      })
      .finally(() => {
        if (alive) setConnecting(false);
      });
    return () => {
      alive = false;
    };
  }, []);
  useEffect(() => {
    if (!api || !role) return;
    let alive = true;
    let running = false;
    const refresh = async () => {
      if (running || pending.current || document.visibilityState === "hidden")
        return;
      running = true;
      try {
        const workspace = await api.workspace();
        if (alive && !pending.current) {
          setState(adaptWorkspace(workspace));
          setConnectionError("");
        }
      } catch (e) {
        if (alive) {
          setConnectionError((e as Error).message);
          if (!api.authenticated) setRole(null);
        }
      } finally {
        running = false;
      }
    };
    const timer = setInterval(refresh, 5000);
    document.addEventListener("visibilitychange", refresh);
    return () => {
      alive = false;
      clearInterval(timer);
      document.removeEventListener("visibilitychange", refresh);
    };
  }, [role]);
  const [page, setPage] = useState("Dashboard");
  const [search, setSearch] = useState("");
  const [filter, setFilter] = useState("All");
  const [detail, setDetail] = useState<{ kind: string; id: string } | null>(
    null,
  );
  const [editor, setEditor] = useState<{
    kind: EditorKind;
    id?: string;
  } | null>(null);
  const [toast, setToast] = useState("");
  const [mobileMenu, setMobileMenu] = useState(false);
  const [globalSearch, setGlobalSearch] = useState("");
  const [notifications, setNotifications] = useState(false);
  const [resetOpen, setResetOpen] = useState(false);
  const [report, setReport] = useState(false);
  const [activeRoute, setActiveRoute] = useState("route-2");
  const [settingsTab, setSettingsTab] = useState("School profile");
  const [reason, setReason] = useState("");
  const platform = role === "Platform Super Administrator";
  const actor =
    state.remote?.user.name ?? (platform ? "Alex Morgan" : "Dr. Meera Nair");
  const school = state.schools[0];
  const schoolSuspended = school.status === "Suspended";
  useEffect(() => {
    if (!api) {
      setDemoSaved(writeDemoState(state));
      setDemoRecovery(demoRecoveryKey());
    }
  }, [state]);
  useEffect(() => {
    if (api) return;
    const changed = (event: StorageEvent) => {
      if (event.key !== DEMO_STORAGE && event.key !== null) return;
      const saved = event.key === null ? initialState() : parseDemoState(event.newValue);
      if (saved) {
        stateRef.current = saved;
        setState(saved);
        setDemoSaved(true);
      }
    };
    window.addEventListener("storage", changed);
    return () => window.removeEventListener("storage", changed);
  }, [api]);
  useEffect(() => {
    if (toast) {
      const timer = setTimeout(() => setToast(""), 4500);
      return () => clearTimeout(timer);
    }
  }, [toast]);
  const change: Change = async (fn, action, record, detailText = "") => {
    const snapshot = api || !demoSaved ? stateRef.current : readDemoState() ?? stateRef.current;
    if (!platform && snapshot.schools[0].status === "Suspended") {
      setToast(
        "School operations are suspended. Platform reactivation is required.",
      );
      return false;
    }
    if (api) {
      if (pending.current) {
        setToast(
          "A change is being saved. Please wait for the server response.",
        );
        return false;
      }
      pending.current = true;
      setBusy(true);
      setConnectionError("");
      const previous = stateRef.current;
      const next = structuredClone(previous);
      fn(next);
      try {
        const workspace = await saveChange(
          api,
          previous,
          next,
          action,
          record,
          detailText,
        );
        setState(adaptWorkspace(workspace));
        if (api.lastInvitation) {
          setInvitation(api.lastInvitation);
          api.lastInvitation = null;
        }
        setToast(action + " · saved to Sarathy");
        return true;
      } catch (error) {
        const message = (error as Error).message;
        setToast("Could not save: " + message);
        setConnectionError(message);
        try {
          setState(adaptWorkspace(await api.workspace()));
        } catch {
          /* Retain last acknowledged snapshot. */
        }
        return false;
      } finally {
        pending.current = false;
        setBusy(false);
      }
    }
    const next = structuredClone(snapshot);
    fn(next);
    recordAudit(next, actor, action, record, detailText);
    stateRef.current = next;
    const saved = writeDemoState(next);
    setState(next);
    setDemoSaved(saved);
    setToast(action + (saved ? " · saved in this browser" : " · used for this session; browser storage is unavailable"));
    return true;
  };
  const nav = (next: string) => {
    setPage(next);
    setSearch("");
    setFilter("All");
    setMobileMenu(false);
    setGlobalSearch("");
  };
  const open = (kind: string, id: string) => {
    setReason("");
    setDetail({ kind, id });
  };
  const edit = (kind: EditorKind, id?: string) => {
    setDetail(null);
    setEditor({ kind, id });
  };
  const name = (id: string) => state.staff.find((x) => x.id === id)?.name ?? id;
  const routeName = (id: string) =>
    state.routes.find((x) => x.id === id)?.name ?? id;
  const busName = (id: string) =>
    state.buses.find((x) => x.id === id)?.reg ?? id;
  const countActive = state.trips.filter((t) =>
    ["Active", "Interrupted"].includes(t.status),
  ).length;
  const pendingStaff = state.staff.filter((x) =>
    ["Submitted", "Under Review", "Not Submitted"].includes(x.status),
  ).length;
  const issues = state.buses.filter(
    (x) =>
      x.status !== "Approved" ||
      vehicleIssues(x, state.config.mandatoryDocs).length,
  ).length;
  const activeTrips = state.trips.filter((x) =>
    ["Active", "Interrupted"].includes(x.status),
  );
  const matches = (...values: unknown[]) =>
    values.join(" ").toLowerCase().includes(search.toLowerCase());
  const download = (kind = "Trips") => {
    const rows =
      kind === "Students"
        ? state.students
        : kind === "Staff"
          ? state.staff
          : kind === "Schools"
            ? state.schools
            : kind === "Announcements"
              ? state.notices
              : kind === "Incidents"
                ? state.incidents
                : kind === "Audit"
                  ? state.audit
                  : kind === "Fleet"
                    ? state.buses.map((b) => ({
                        id: b.id,
                        registration: b.reg,
                        status: b.status,
                        documents: b.docs
                          .map((d) => `${d.type}: ${d.status}`)
                          .join("; "),
                      }))
                    : kind === "Maintenance"
                      ? state.records
                      : state.trips;
    const keys = Object.keys(rows[0] ?? {});
    const blob = new Blob(
      [
        [
          keys.map(csvCell).join(","),
          ...rows.map((r) =>
            keys
              .map((k) => csvCell((r as unknown as Record<string, unknown>)[k]))
              .join(","),
          ),
        ].join("\n"),
      ],
      { type: "text/csv;charset=utf-8;" },
    );
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = `sarathy-demo-${kind.toLowerCase()}.csv`;
    a.click();
    URL.revokeObjectURL(a.href);
    setToast(
      api
        ? "Current workspace CSV downloaded"
        : "Local demonstration CSV downloaded",
    );
  };
  if (connecting)
    return (
      <div className="connection-screen" role="status">
        <Brand />
        <p>Restoring your secure workspace…</p>
      </div>
    );
  if (!role)
    return (
      <>
        <Login
          api={api}
          onLogin={async (r) => {
            if (api) {
              await acceptLogin(r);
              return;
            }
            setRole(r);
            try { sessionStorage.setItem(DEMO_ROLE_STORAGE, r); } catch { /* Session-only browser. */ }
            const next = structuredClone((demoSaved ? readDemoState() : null) ?? stateRef.current);
            recordAudit(next,
              r === "School Administrator" ? "Dr. Meera Nair" : "Alex Morgan",
              "Demo login", "Local session", "Password and OTP flow simulated");
            stateRef.current = next;
            setDemoSaved(writeDemoState(next));
            setState(next);
          }}
        />
        {connectionError && (
          <div className="connection-login-error" role="alert">
            {connectionError}
          </div>
        )}
      </>
    );
  const stats = platform
    ? [
        {
          label: "School organisations",
          value: state.schools.length,
          sub: "Invitation-based onboarding",
          icon: SchoolIcon,
          tone: "yellow",
        },
        {
          label: "Platform users",
          value:
            state.staff.length +
            state.admins.length +
            (api ? (state.remote?.workspace.guardians?.length ?? 0) : 4),
          sub: api
            ? "Accounts in the scoped workspace"
            : "Across all demo roles",
          icon: Users,
          tone: "blue",
        },
        {
          label: "Registered buses",
          value: state.buses.length,
          sub: `${issues} compliance attention`,
          icon: BusFront,
          tone: "green",
        },
        {
          label: "Recorded trips",
          value: state.trips.length,
          sub: `${countActive} currently active`,
          icon: RouteIcon,
          tone: "purple",
        },
      ]
    : [
        {
          label: "Operational buses",
          value: `${state.buses.length - issues}`,
          sub: `of ${state.buses.length} registered vehicles`,
          icon: BusFront,
          tone: "yellow",
        },
        {
          label: "Active trips",
          value: countActive,
          sub: "Journeys in progress",
          icon: RouteIcon,
          tone: "blue",
        },
        {
          label: "Transport students",
          value: state.students.length,
          sub: "School-managed records",
          icon: Users,
          tone: "green",
        },
        {
          label: "Needs attention",
          value:
            issues +
            state.incidents.filter((i) => i.status !== "Resolved").length,
          sub: "Compliance & open incidents",
          icon: TriangleAlert,
          tone: "red",
        },
      ];
  const headingAction: Record<string, [string, EditorKind]> = {
    "Students & Parents": ["Add student", "student"],
    "Staff Management": ["Invite staff", "staff"],
    "Fleet & Vehicles": ["Register vehicle", "bus"],
    "Routes & Stops": ["Create route", "route"],
    "Trip Scheduling": ["Create trip", "trip"],
    Maintenance: ["Add record", "record"],
    Announcements: ["New announcement", "notice"],
    "Incidents & Reports": ["Record incident", "incident"],
    Schools: ["Invite a school", "school"],
  };
  const rowButton = (kind: string, id: string) => (
    <button
      className="row-action"
      onClick={() => open(kind, id)}
      aria-label={`View ${id}`}
    >
      <ArrowUpRight size={17} />
    </button>
  );
  const table = (headers: string[], rows: ReactNode[], emptyText?: string) => (
    <div className="table-scroll">
      <table>
        <thead>
          <tr>
            {headers.map((h) => (
              <th key={h}>{h}</th>
            ))}
          </tr>
        </thead>
        <tbody>{rows}</tbody>
      </table>
      {!rows.length && <Empty text={emptyText} />}
    </div>
  );
  const toolBar = (placeholder: string, options: string[] = []) => (
    <div className="table-toolbar">
      <div className="search-box">
        <Search size={17} />
        <input
          aria-label="Search current records"
          placeholder={placeholder}
          value={search}
          onChange={(e) => setSearch(e.target.value)}
        />
        {search && (
          <button onClick={() => setSearch("")} aria-label="Clear search">
            <X size={15} />
          </button>
        )}
      </div>
      <div className="toolbar-right">
        {options.length > 0 && (
          <select
            aria-label="Filter records"
            value={filter}
            onChange={(e) => setFilter(e.target.value)}
          >
            {["All", ...options].map((x) => (
              <option key={x}>{x}</option>
            ))}
          </select>
        )}
        <button
          className="button secondary small"
          onClick={() =>
            download(
              (
                {
                  "Students & Parents": "Students",
                  "Staff Management": "Staff",
                  Schools: "Schools",
                  Announcements: "Announcements",
                  "Incidents & Reports": "Incidents",
                  "Audit Logs": "Audit",
                } as Record<string, string>
              )[page] ??
                (page.includes("Fleet")
                  ? "Fleet"
                  : page === "Maintenance"
                    ? "Maintenance"
                    : "Trips"),
            )
          }
        >
          <ArrowDownToLine size={15} />
          Export
        </button>
      </div>
    </div>
  );
  const tripRows = (list: Trip[]) =>
    list.map((t) => (
      <tr key={t.id}>
        <td>
          <button className="record-link" onClick={() => open("trip", t.id)}>
            {t.id}
          </button>
          <small>{t.recurring}</small>
        </td>
        <td>
          {t.routeSnapshot?.name ?? routeName(t.route)}
          <small>{t.date}</small>
        </td>
        <td>
          {t.departure}
          <span className="muted"> → {t.arrival}</span>
        </td>
        <td>
          {t.bus}
          <small>{busName(t.bus)}</small>
        </td>
        <td>
          {name(t.driver)}
          <small>{name(t.attendant)}</small>
        </td>
        <td>
          <Badge>{t.status}</Badge>
          {t.operational !== "On Schedule" && <small>{t.operational}</small>}
        </td>
        <td>{rowButton("trip", t.id)}</td>
      </tr>
    ));
  const fleetTable = (list = state.buses) =>
    table(
      [
        "Vehicle",
        "Model / capacity",
        "Operational status",
        "Documents",
        "Assigned team",
        "",
      ],
      list
        .filter(
          (b) =>
            matches(b.id, b.reg, b.model) &&
            (filter === "All" || b.status === filter),
        )
        .map((b) => (
          <tr key={b.id}>
            <td>
              <div className="cell-identity">
                <span className="table-icon">
                  <BusFront size={20} />
                </span>
                <div>
                  <button
                    className="record-link"
                    onClick={() => open("bus", b.id)}
                  >
                    {b.id}
                  </button>
                  <small>{b.reg}</small>
                </div>
              </div>
            </td>
            <td>
              {b.model}
              <small>
                {b.capacity} seats · {b.year}
              </small>
            </td>
            <td>
              <Badge>{b.status}</Badge>
            </td>
            <td>
              {vehicleIssues(b, state.config.mandatoryDocs).length ? (
                <span className="text-danger">Review required</span>
              ) : (
                <span className="text-success">Valid & verified</span>
              )}
              <small>{b.docs.length} document records</small>
            </td>
            <td>
              {name(b.driver)}
              <small>{name(b.attendant)}</small>
            </td>
            <td>{rowButton("bus", b.id)}</td>
          </tr>
        )),
    );
  const viewProps = {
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
    setResetOpen: (value: boolean) => {
      if (api) {
        setToast(
          "The permanent demo database stays available. Server data cannot be reset from this browser.",
        );
        return;
      }
      setResetOpen(value);
    },
    download,
  };
  return (
    <BackendContext.Provider
      value={
        api
          ? {
              api,
              state,
              refresh: async () =>
                setState(adaptWorkspace(await api.workspace())),
            }
          : null
      }
    >
      <div className="app-shell" aria-busy={busy}>
        <aside className={`sidebar ${mobileMenu ? "is-open" : ""}`}>
          <div className="sidebar-brand">
            <Brand />
            <button
              className="icon-button mobile-only"
              onClick={() => setMobileMenu(false)}
              aria-label="Close navigation"
            >
              <X size={20} />
            </button>
          </div>
          <div className="workspace-selector">
            <div className="workspace-symbol">
              {platform ? <Shield size={18} /> : <SchoolIcon size={18} />}
            </div>
            <div>
              <strong>
                {platform ? "Platform workspace" : state.config.schoolName}
              </strong>
              <small>
                {platform ? "Super Administrator" : "School Administrator"}
              </small>
            </div>
            <ChevronDown size={14} />
          </div>
          <small className="nav-label">WORKSPACE</small>
          <nav aria-label="Main navigation">
            {(platform ? menuPlatform : menuSchool).map(([label, Icon]) => (
              <button
                key={label}
                className={page === label ? "active" : ""}
                onClick={() => nav(label)}
              >
                <Icon size={18} />
                <span>{label}</span>
                {((label === "Approvals & Review" && issues) ||
                  (label === "Incidents & Reports" &&
                    state.incidents.some((i) => i.status === "Open"))) && (
                  <b className="nav-count">
                    {label === "Approvals & Review"
                      ? issues
                      : state.incidents.filter((i) => i.status === "Open")
                          .length}
                  </b>
                )}
              </button>
            ))}
          </nav>
          <div className="sidebar-bottom">
            <div className="demo-note">
              <ShieldCheck size={17} />
              <div>
                <strong>A safer journey, together.</strong>
                <small>
                  {api
                    ? state.remote?.user.isDemo
                      ? "Permanent demo school · server data"
                      : "Connected school workspace"
                    : "Fictional school · local demo"}
                </small>
              </div>
            </div>
            <button
              className="sidebar-profile"
              onClick={() => setDetail({ kind: "session", id: "" })}
            >
              <span className="avatar">{platform ? "AM" : "MN"}</span>
              <div>
                <strong>{actor}</strong>
                <small>
                  {platform ? "Platform administrator" : "School administrator"}
                </small>
              </div>
              <MoreHorizontal size={17} />
            </button>
          </div>
        </aside>
        {mobileMenu && (
          <div className="nav-scrim" onClick={() => setMobileMenu(false)} />
        )}
        <div className="main-area">
          <header className="topbar">
            <button
              className="icon-button mobile-only"
              aria-label="Open navigation"
              onClick={() => setMobileMenu(true)}
            >
              <Menu size={21} />
            </button>
            <div className="global-search">
              <Search size={18} />
              <input
                aria-label="Search workspace"
                value={globalSearch}
                onChange={(e) => setGlobalSearch(e.target.value)}
                placeholder={
                  platform
                    ? "Search schools, users, vehicles…"
                    : "Search students, staff, buses, routes…"
                }
              />
              <kbd>⌕</kbd>
              {globalSearch && (
                <div className="search-results">
                  {[
                    ...state.students.map((s) => ({
                      label: s.name,
                      sub: s.id,
                      kind: "student",
                      id: s.id,
                    })),
                    ...state.staff.map((s) => ({
                      label: s.name,
                      sub: s.role,
                      kind: "staff",
                      id: s.id,
                    })),
                    ...state.buses.map((b) => ({
                      label: b.reg,
                      sub: b.id,
                      kind: "bus",
                      id: b.id,
                    })),
                    ...state.routes.map((r) => ({
                      label: r.name,
                      sub: r.id,
                      kind: "route",
                      id: r.id,
                    })),
                  ]
                    .filter(
                      (x) =>
                        x.label
                          .toLowerCase()
                          .includes(globalSearch.toLowerCase()) ||
                        x.sub
                          .toLowerCase()
                          .includes(globalSearch.toLowerCase()),
                    )
                    .slice(0, 6)
                    .map((x) => (
                      <button
                        key={x.id}
                        onClick={() => {
                          open(x.kind, x.id);
                          setGlobalSearch("");
                        }}
                      >
                        <Search size={15} />
                        <span>
                          {x.label}
                          <small>{x.sub}</small>
                        </span>
                        <ArrowUpRight size={15} />
                      </button>
                    ))}
                  <button onClick={() => setGlobalSearch("")}>
                    Close search
                  </button>
                </div>
              )}
            </div>
            <div className="topbar-right">
              <span className="demo-pill">
                <span />
                {api
                  ? state.remote?.user.isDemo
                    ? "ST. CARLOS DEMO"
                    : "CONNECTED"
                  : "LOCAL DEMO"}
              </span>
              <div className="notification-anchor">
                <button
                  className="icon-button notification"
                  aria-label="Open notifications"
                  onClick={() => setNotifications(!notifications)}
                >
                  <Bell size={20} />
                  <i />
                </button>
                {notifications && (
                  <div className="notification-panel">
                    {api ? (
                      <>
                        <h3>
                          Notifications{" "}
                          <Badge>
                            {state.remote?.workspace.notifications?.filter(
                              (n: any) => !n.read,
                            ).length ?? 0}{" "}
                            unread
                          </Badge>
                        </h3>
                        {(state.remote?.workspace.notifications ?? []).map(
                          (n: any) => (
                            <button
                              key={n.id}
                              onClick={async () => {
                                try {
                                  const response = await api.command(
                                    "notification.read",
                                    { id: n.id },
                                    state.remote?.revision,
                                  );
                                  setState(adaptWorkspace(response.workspace));
                                } catch (e) {
                                  setToast((e as Error).message);
                                }
                              }}
                            >
                              <span className="alert-icon">
                                <Bell size={18} />
                              </span>
                              <div>
                                <strong>{n.title}</strong>
                                <p>{n.message}</p>
                                <small>
                                  {new Date(n.time).toLocaleString("en-IN")} ·{" "}
                                  {n.read ? "Read" : "Unread"}
                                </small>
                              </div>
                            </button>
                          ),
                        )}
                        {!state.remote?.workspace.notifications?.length && (
                          <p className="muted">You’re up to date.</p>
                        )}
                      </>
                    ) : (
                      <>
                        {" "}
                        <h3>
                          Notifications <Badge>Demo</Badge>
                        </h3>
                        <button
                          onClick={() => {
                            nav(
                              platform
                                ? "Approvals & Review"
                                : "Fleet & Vehicles",
                            );
                            setNotifications(false);
                          }}
                        >
                          <span className="alert-icon">
                            <FileCheck size={18} />
                          </span>
                          <div>
                            <strong>Vehicle compliance needs attention</strong>
                            <p>Bus 03 has an expired document.</p>
                            <small>23 Nov · Demonstration record</small>
                          </div>
                        </button>
                        <button
                          onClick={() => {
                            nav("Trip Monitoring");
                            setNotifications(false);
                          }}
                        >
                          <span className="alert-icon blue">
                            <MapPin size={18} />
                          </span>
                          <div>
                            <strong>Trip monitoring is available</strong>
                            <p>View simulated or last known bus positions.</p>
                            <small>No live GPS connection</small>
                          </div>
                        </button>
                      </>
                    )}
                  </div>
                )}
              </div>
              <span className="header-divider" />
              <button
                className="profile-button"
                onClick={() => setDetail({ kind: "session", id: "" })}
              >
                <span className="avatar">{platform ? "AM" : "MN"}</span>
                <span>
                  <strong>{actor}</strong>
                  <small>{platform ? "Platform admin" : "School admin"}</small>
                </span>
                <ChevronDown size={15} />
              </button>
            </div>
          </header>
          <main>
            {!api && <OfflineDemoBanner saved={demoSaved} recovery={demoRecovery} />}
            <div className="breadcrumbs">
              <span>{platform ? "Platform" : state.config.schoolName}</span>
              <ChevronRight size={12} />
              <span>{page}</span>
            </div>
            <div className="page-heading">
              <div>
                <div className="eyebrow">
                  {page === "Dashboard"
                    ? api
                      ? new Date(state.remote?.serverTime ?? Date.now())
                          .toLocaleDateString("en-IN", {
                            weekday: "long",
                            day: "numeric",
                            month: "long",
                            year: "numeric",
                            timeZone: "Asia/Kolkata",
                          })
                          .toUpperCase()
                      : "MONDAY, 23 NOVEMBER 2026"
                    : platform
                      ? "SARATHY PLATFORM"
                      : "SCHOOL TRANSPORTATION"}
                </div>
                <h1>
                  {page === "Dashboard"
                    ? platform
                      ? "Platform overview"
                      : api
                        ? "Welcome, " + actor
                        : "Good morning, Dr. Meera " + "☀"
                    : page}
                </h1>
                <p>
                  {platform && page === "Dashboard"
                    ? "An overview of schools, compliance and operations."
                    : subtitles[page]}
                </p>
              </div>
              <div className="heading-actions">
                {page === "Dashboard" ? (
                  <>
                    <button
                      className="button secondary"
                      onClick={() => setReport(true)}
                    >
                      <ArrowDownToLine size={16} />
                      Export report
                    </button>
                    {!platform && (
                      <button
                        className="button primary"
                        onClick={() => edit("trip")}
                      >
                        <Plus size={17} />
                        Create trip
                      </button>
                    )}
                  </>
                ) : headingAction[page] &&
                  !schoolSuspended &&
                  !(api && page === "Maintenance") ? (
                  <button
                    className="button primary"
                    onClick={() => edit(headingAction[page][1])}
                  >
                    <Plus size={17} />
                    {headingAction[page][0]}
                  </button>
                ) : null}
              </div>
            </div>
            {schoolSuspended && !platform && (
              <div className="callout danger">
                <TriangleAlert size={20} />
                <div>
                  <strong>School operations are suspended.</strong>
                  <p>
                    Existing records are retained. Ask the platform
                    administrator to review school access.
                  </p>
                </div>
              </div>
            )}
            {connectionError && (
              <div className="callout danger" role="alert">
                <TriangleAlert size={20} />
                <span>
                  {connectionError} The last acknowledged data remains visible.
                </span>
              </div>
            )}
            {busy && (
              <div className="saving-indicator" role="status">
                Saving to Sarathy…
              </div>
            )}
            <DashboardPage {...viewProps} />
            <SchoolPages {...viewProps} />
            <PlatformPages {...viewProps} />
            <WorkspaceSettings {...viewProps} />
            <footer className="page-footer">
              <span>
                <Brand compact />
                Sarathy · Safe journeys, shared responsibility.
              </span>
              <span>
                {api ? (
                  <>
                    {state.remote?.user.isDemo
                      ? "Permanent St. Carlos demo"
                      : "School workspace"}
                    <i />
                    Saved on the server
                  </>
                ) : (
                  <>
                    Fictional demo data <i /> Saved only in this browser
                  </>
                )}
              </span>
            </footer>
          </main>
        </div>
        {toast && (
          <div className="toast" role="status">
            <CheckCircle2 size={19} />
            {toast}
            <button
              aria-label="Dismiss notification"
              onClick={() => setToast("")}
            >
              <X size={16} />
            </button>
          </div>
        )}
        {editor && (
          <Modal
            title={
              (editor.id ? "Edit " : "") +
              {
                student: "Student & guardian",
                staff: "Staff invitation",
                bus: "Vehicle registration",
                route: "Route & stops",
                trip: "Trip schedule",
                notice: "School announcement",
                incident: "Operational incident",
                record: "Fleet operational record",
                school: "Invite a school",
                admin: "Invite administrator",
              }[editor.kind]
            }
            subtitle={
              api
                ? "Connected workspace · changes are validated and saved by Sarathy"
                : "Local demonstration · no information is sent externally"
            }
            wide={["bus", "route", "trip"].includes(editor.kind)}
            onClose={() => setEditor(null)}
          >
            <Editor
              kind={editor.kind}
              id={editor.id}
              state={state}
              change={change}
              onClose={() => setEditor(null)}
            />
          </Modal>
        )}
        {detail && (
          <Modal
            title={
              detail.kind === "session"
                ? api
                  ? "Your Sarathy session"
                  : "Your demonstration session"
                : detail.kind === "parents"
                  ? "Guardian relationships"
                  : detail.kind[0].toUpperCase() +
                    detail.kind.slice(1) +
                    " details"
            }
            subtitle={
              detail.id ||
              (api
                ? "Sarathy · connected workspace"
                : "Sarathy · local frontend demonstration")
            }
            wide={["trip", "bus", "route"].includes(detail.kind)}
            onClose={() => setDetail(null)}
          >
            <Detail
              detail={detail}
              state={state}
              platform={platform}
              change={change}
              edit={edit}
              reason={reason}
              setReason={setReason}
              onClose={() => setDetail(null)}
              logout={async () => {
                if (api) {
                  try {
                    await api.logout();
                  } catch (e) {
                    setToast((e as Error).message);
                  }
                  setState(emptyConnectedState());
                }
                try { sessionStorage.removeItem(DEMO_ROLE_STORAGE); } catch { /* Session-only browser. */ }
                setRole(null);
                setDetail(null);
                nav("Dashboard");
              }}
              reset={() => {
                if (api) {
                  setToast(
                    "The permanent demo database is retained. A browser reset cannot erase server records.",
                  );
                  return;
                }
                setResetOpen(true);
              }}
              download={download}
            />
          </Modal>
        )}
        {invitation && (
          <Modal
            title="Invitation created"
            subtitle="The account holder must verify their own contact and choose a password"
            onClose={() => setInvitation(null)}
          >
            <p>
              An invitation was created for <strong>{invitation.email}</strong>.
              Share it privately with the intended recipient. It expires{" "}
              {invitation.expiresAt
                ? new Date(invitation.expiresAt).toLocaleString("en-IN")
                : "according to the school policy"}
              .
            </p>
            <Field label="Private invitation token">
              <input
                readOnly
                value={
                  invitation.token ??
                  invitation.code ??
                  "Delivery managed by the school"
                }
              />
            </Field>
            <p className="muted small-text">
              Account activation, document review and guardian relationship
              approval remain separate. A delivery service must be configured
              for automatic email or SMS.
            </p>
            <button
              className="button primary"
              onClick={() => setInvitation(null)}
            >
              Done
            </button>
          </Modal>
        )}
        {resetOpen && !api && (
          <Modal
            title="Reset local demonstration?"
            subtitle="This removes all changes saved by this web demo in this browser."
            onClose={() => setResetOpen(false)}
          >
            <p>
              Restore the original fictional school, vehicles, staff, trips and
              records. This action affects only the local web demonstration.
            </p>
            <div className="form-footer">
              <button
                className="button secondary"
                onClick={() => setResetOpen(false)}
              >
                Keep my changes
              </button>
              <button
                className="button danger-button"
                onClick={() => {
                  const restored = initialState();
                  stateRef.current = restored;
                  setDemoSaved(writeDemoState(restored));
                  setState(restored);
                  setResetOpen(false);
                  setDetail(null);
                  setToast("Local demonstration restored");
                }}
              >
                Reset local data
              </button>
            </div>
          </Modal>
        )}
        {report && (
          <Modal
            title="Export operational report"
            subtitle={
              api
                ? "CSV exports contain the current authorised workspace records."
                : "Local CSV files contain fictional demonstration records."
            }
            onClose={() => setReport(false)}
          >
            <div className="export-options">
              {["Trips", "Fleet", "Maintenance", "Audit"].map((x) => (
                <button key={x} onClick={() => download(x)}>
                  <FileText size={21} />
                  <span>
                    <strong>{x} report</strong>
                    <small>
                      {api
                        ? "CSV · current workspace records"
                        : "CSV · current local records"}
                    </small>
                  </span>
                  <ArrowDownToLine size={18} />
                </button>
              ))}
            </div>
          </Modal>
        )}
      </div>
    </BackendContext.Provider>
  );
}
