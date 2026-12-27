import { useBackend } from "./api/context";
import { schoolTime } from "./api/workspace";
import PasswordForm from "./PasswordForm";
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
export default function Detail({
  detail,
  state,
  platform,
  change,
  edit,
  reason,
  setReason,
  onClose,
  logout,
  reset,
  download,
}: {
  detail: { kind: string; id: string };
  state: State;
  platform: boolean;
  change: Change;
  edit: (kind: EditorKind, id?: string) => void;
  reason: string;
  setReason: (v: string) => void;
  onClose: () => void;
  logout: () => void;
  reset: () => void;
  download: (kind?: string) => void;
}) {
  const { kind, id } = detail;
  const name = (id: string) => state.staff.find((x) => x.id === id)?.name ?? id;
  const history = (entries: string[]) => (
    <div className="history">
      <h3>Recorded history</h3>
      {entries.map((h, i) => (
        <div className="timeline-item" key={i}>
          <p>{h}</p>
        </div>
      ))}
    </div>
  );
  const backend = useBackend();
  const [operationError, setOperationError] = useState("");
  const today = state.remote
    ? schoolTime(
        state.remote.serverTime,
        state.remote.workspace.school.timezone,
      ).date
    : DEMO_DATE;
  const reasonField = (label = "Decision reason") => (
    <Field label={label}>
      <textarea
        aria-label={label}
        rows={2}
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        placeholder="Record a reason for this change…"
      />
    </Field>
  );
  if (kind === "session")
    return (
      <>
        <div className="session-card">
          <span className="avatar large">{platform ? "AM" : "MN"}</span>
          <div>
            <h2>
              {state.remote?.user.name ??
                (platform ? "Alex Morgan" : "Dr. Meera Nair")}
            </h2>
            <p>
              {platform
                ? "Platform Super Administrator"
                : "School Administrator"}
            </p>
            <small>
              {state.remote
                ? "Authenticated password + verification code session"
                : "Simulated password + OTP session · browser only"}
            </small>
          </div>
        </div>
        <div className="callout">
          {state.remote
            ? state.remote.user.isDemo
              ? "You are connected to the permanent St. Carlos demo school. Records are saved on the server and are shared across authorised accounts."
              : "Your school account is connected. Roles and record access are enforced by Sarathy."
            : "You are using fictional demonstration records. No real authentication, GPS, messages or regulatory verification services are connected."}
        </div>
        <div className="export-options">
          <button onClick={logout}>
            <LogOut size={19} />
            <span>
              <strong>
                {state.remote ? "Sign out" : "Sign out / switch demo role"}
              </strong>
              <small>
                {state.remote
                  ? "Revoke this authenticated session"
                  : "Clear the current simulated session"}
              </small>
            </span>
            <ChevronRight size={16} />
          </button>
          <button onClick={reset} disabled={!!state.remote}>
            <RotateCcw size={19} />
            <span>
              <strong>
                {state.remote
                  ? "Permanent database retained"
                  : "Reset local demo data"}
              </strong>
              <small>
                {state.remote
                  ? "Browser reset cannot erase school records"
                  : "Restore the original fictional scenario"}
              </small>
            </span>
            <ChevronRight size={16} />
          </button>
        </div>
        {backend && <PasswordForm api={backend.api} />}
      </>
    );
  if (kind === "parents")
    return (
      <>
        <div className="callout">
          OTP verifies contact control. School approval establishes access to a
          student's transport information.
        </div>
        {state.students.map((s) => (
          <div className="permission-row" key={s.id}>
            <Users size={21} />
            <div>
              <strong>
                {s.parent} → {s.name}
              </strong>
              <p>
                {s.email} · {s.className} · <Badge>{s.status}</Badge>
              </p>
              {(s as any).additionalParents?.map((p: any) => (
                <p key={p.email}>
                  {p.name} · {p.email} · Approved
                </p>
              ))}
            </div>
          </div>
        ))}
      </>
    );
  if (kind === "staff") {
    const s = state.staff.find((x) => x.id === id);
    if (!s) return <Empty />;
    const canVerify =
      !!s.document && !!s.licence && (s.role !== "Driver" || s.expiry >= today);
    return (
      <>
        <div className="detail-hero">
          <span className="avatar large pale">
            {s.name
              .split(" ")
              .map((x) => x[0])
              .slice(0, 2)
              .join("")}
          </span>
          <div>
            <h2>{s.name}</h2>
            <p>
              {s.role} · {s.id}
            </p>
          </div>
          <Badge>{s.status}</Badge>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Email address</dt>
            <dd>{s.email}</dd>
          </div>
          <div>
            <dt>Phone number</dt>
            <dd>{s.phone}</dd>
          </div>
          <div>
            <dt>
              {s.role === "Driver"
                ? "Licence number"
                : "Identity / employment reference"}
            </dt>
            <dd>{s.licence || "Not submitted"}</dd>
          </div>
          <div>
            <dt>Document expiry</dt>
            <dd>{s.expiry || "Not submitted"}</dd>
          </div>
          <div>
            <dt>Uploaded document</dt>
            <dd>{s.document || "No document provided"}</dd>
          </div>
          <div>
            <dt>Operational eligibility</dt>
            <dd>
              {staffEligible(s)
                ? "Eligible for assignments"
                : "Restricted until verified and valid"}
            </dd>
          </div>
        </dl>
        {s.reason && <div className="callout">Last decision: {s.reason}</div>}
        {platform ? (
          <div className="callout">
            Platform audit view. Routine verification decisions are made by the
            school administrator.
          </div>
        ) : (
          <>
            <div className="callout">
              A document upload is a submission, not regulatory verification.
              {state.remote
                ? "Reviews are recorded with your authenticated school account."
                : "This demo records school review locally."}
            </div>
            {reasonField()}
            <div className="form-footer wrap">
              <button
                className="button secondary"
                onClick={() => edit("staff", s.id)}
              >
                Edit / upload renewal
              </button>
              <button
                className="button secondary"
                disabled={["Verified", "Suspended"].includes(s.status)}
                onClick={() =>
                  change(
                    (d) =>
                      (d.staff.find((x) => x.id === s.id)!.status =
                        "Under Review"),
                    "Staff review started",
                    s.id,
                  )
                }
              >
                Mark under review
              </button>
              <button
                className="button danger-button"
                disabled={!reason.trim()}
                onClick={() =>
                  change(
                    (d) => {
                      const a = d.staff.find((x) => x.id === s.id)!;
                      a.status =
                        s.status === "Verified" ? "Suspended" : "Rejected";
                      a.reason = reason;
                    },
                    s.status === "Verified"
                      ? "Staff suspended"
                      : "Staff verification rejected",
                    s.id,
                    reason,
                  )
                }
              >
                {s.status === "Verified" ? "Suspend access" : "Reject"}
              </button>
              <button
                className="button primary"
                disabled={
                  !canVerify || s.status === "Verified" || !reason.trim()
                }
                onClick={() =>
                  change(
                    (d) => {
                      const a = d.staff.find((x) => x.id === s.id)!;
                      a.status = "Verified";
                      a.reason = reason;
                    },
                    "Staff verified",
                    s.id,
                    `${s.status} → Verified · ${reason}`,
                  )
                }
              >
                <ShieldCheck size={16} />
                Verify & activate
              </button>
            </div>
            {!canVerify && (
              <p className="text-danger small-text">
                A valid document, identity reference and unexpired driver
                licence are required.
              </p>
            )}
          </>
        )}
      </>
    );
  }
  if (kind === "student") {
    const s = state.students.find((x) => x.id === id);
    if (!s) return <Empty />;
    return (
      <>
        <div className="detail-hero">
          <span className="avatar large pale">
            {s.name
              .split(" ")
              .map((x) => x[0])
              .slice(0, 2)
              .join("")}
          </span>
          <div>
            <h2>{s.name}</h2>
            <p>
              {s.id} · {s.className}
            </p>
          </div>
          <Badge>{s.status}</Badge>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Guardian</dt>
            <dd>{s.parent}</dd>
          </div>
          <div>
            <dt>Contact</dt>
            <dd>
              {s.email}
              <small>{s.phone}</small>
            </dd>
          </div>
          <div>
            <dt>Transportation route</dt>
            <dd>{state.routes.find((r) => r.id === s.route)?.name}</dd>
          </div>
          <div>
            <dt>Assigned stop</dt>
            <dd>{s.stop}</dd>
          </div>
        </dl>
        {(s as any).additionalParents?.map((p: any) => (
          <div className="callout" key={p.email}>
            <Users size={17} />
            <span>
              {state.remote
                ? p.approved
                  ? "Approved guardian"
                  : "Guardian awaiting approval"
                : "Additional approved guardian"}
              : {p.name} · {p.email}
            </span>
            {state.remote && !platform && (
              <button
                className="button secondary small"
                disabled={!p.contactVerified}
                onClick={() =>
                  change(
                    (d) => {
                      const parent = d.students
                        .find((c) => c.id === s.id)!
                        .additionalParents!.find((g) => g.id === p.id)!;
                      parent.approved = !parent.approved;
                    },
                    p.approved
                      ? "Guardian relationship revoked"
                      : "Guardian relationship approved",
                    s.id,
                    `${p.name} → ${s.name}`,
                  )
                }
              >
                {p.approved
                  ? "Revoke link"
                  : p.contactVerified
                    ? "Approve link"
                    : "Contact unverified"}
              </button>
            )}
          </div>
        ))}
        <div className="callout">
          <ShieldCheck size={18} />
          Guardian access is limited to approved linked students. One guardian
          may have multiple approved links.
        </div>
        {!platform && (
          <>
            <div className="form-footer wrap">
              <button
                className="button secondary"
                onClick={() => edit("student", s.id)}
              >
                Edit student / assignment
              </button>
              {!state.remote && ["Invited", "Revoked"].includes(s.status) && (
                <button
                  className="button secondary"
                  onClick={() =>
                    change(
                      (d) =>
                        (d.students.find((x) => x.id === s.id)!.status =
                          "Pending Approval"),
                      "Parent invitation accepted (simulated)",
                      s.id,
                      "Contact verified with demo OTP; relationship awaits school approval",
                    )
                  }
                >
                  Simulate invitation acceptance
                </button>
              )}
              <button
                className="button primary"
                disabled={s.status !== "Pending Approval"}
                onClick={() =>
                  change(
                    (d) =>
                      (d.students.find((x) => x.id === s.id)!.status =
                        "Approved"),
                    "Parent relationship approved",
                    s.id,
                    `${s.parent} → ${s.name}; contact verification does not establish guardianship`,
                  )
                }
              >
                <Check size={16} />
                Approve relationship
              </button>
            </div>
            {reasonField("Revocation reason")}
            <button
              className="button danger-button"
              disabled={s.status !== "Approved" || !reason.trim()}
              onClick={() =>
                change(
                  (d) =>
                    (d.students.find((x) => x.id === s.id)!.status = "Revoked"),
                  "Parent relationship revoked",
                  s.id,
                  reason,
                )
              }
            >
              Revoke guardian access
            </button>
          </>
        )}
      </>
    );
  }
  if (kind === "bus") {
    const b = state.buses.find((x) => x.id === id);
    if (!b) return <Empty />;
    const problems = vehicleIssues(b, state.config.mandatoryDocs);
    return (
      <>
        <div className="bus-detail-banner">
          <div className="bus-photo">
            <img
              src={`/assets/${["bus-1", "bus-2", "bus-3"].includes(b.id) ? b.id : "bus-1"}.png`}
              alt="Fictional St. Carlos school bus illustration"
            />
          </div>
          <div>
            <small>FICTIONAL VEHICLE</small>
            <h2>
              {b.id} · {b.reg}
            </h2>
            <p>
              {b.model} · {b.capacity} seats · {b.year}
            </p>
            <Badge>{b.status}</Badge>
          </div>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Ownership</dt>
            <dd>{b.owner}</dd>
          </div>
          <div>
            <dt>Assigned team</dt>
            <dd>
              {name(b.driver)}
              <small>{name(b.attendant)}</small>
            </dd>
          </div>
          <div>
            <dt>Chassis number</dt>
            <dd>{b.chassis}</dd>
          </div>
          <div>
            <dt>Engine number</dt>
            <dd>{b.engine}</dd>
          </div>
        </dl>
        <h3>Document compliance</h3>
        {operationError && (
          <p className="form-error" role="alert">
            {operationError}
          </p>
        )}
        {state.remote && !platform && reasonField("Document review reason")}
        <div className="document-list">
          {b.docs.map((doc) => (
            <div key={doc.type}>
              <span className="file-icon">
                <FileText size={18} />
              </span>
              <div>
                <strong>
                  {doc.type}
                  {state.config.mandatoryDocs.includes(doc.type) && (
                    <small className="inline"> · required</small>
                  )}
                </strong>
                <small>
                  {doc.file || "Not uploaded"} · expires{" "}
                  {doc.expiry || "not set"}
                </small>
              </div>
              <Badge>
                {doc.expiry && doc.expiry < today ? "Expired" : doc.status}
              </Badge>
              {backend && doc.id && doc.downloadUrl && (
                <button
                  className="button secondary small"
                  onClick={async () => {
                    try {
                      const blob = await backend.api.documentFile(doc.id!);
                      const url = URL.createObjectURL(blob);
                      const a = document.createElement("a");
                      a.href = url;
                      a.download = `${doc.type}.${blob.type === "application/pdf" ? "pdf" : blob.type === "image/png" ? "png" : "jpg"}`;
                      a.click();
                      setTimeout(() => URL.revokeObjectURL(url), 1000);
                    } catch (e) {
                      setOperationError((e as Error).message);
                    }
                  }}
                >
                  Download
                </button>
              )}
              {!platform &&
                ["Uploaded", "Under Review"].includes(doc.status) && (
                  <button
                    className="button secondary small"
                    disabled={
                      !doc.file ||
                      !doc.number ||
                      (!state.remote && !doc.issue) ||
                      (!!state.remote && !reason.trim()) ||
                      doc.expiry < today
                    }
                    onClick={() =>
                      change(
                        (d) =>
                          (d.buses
                            .find((x) => x.id === b.id)!
                            .docs.find((x) => x.type === doc.type)!.status =
                            "Verified"),
                        "Vehicle document verified",
                        b.id,
                        state.remote
                          ? reason
                          : `${doc.type} · school review recorded`,
                      )
                    }
                  >
                    Verify
                  </button>
                )}
            </div>
          ))}
        </div>
        {problems.length > 0 && (
          <div className="callout danger">
            <TriangleAlert size={19} />
            <div>
              <strong>Operational approval blocked</strong>
              {problems.map((p) => (
                <p key={p}>{p}</p>
              ))}
            </div>
          </div>
        )}
        {platform ? (
          <div className="callout">
            Platform review retains school decisions. Final operational approval
            belongs to the school administrator.
          </div>
        ) : (
          <div className="form-footer">
            <button
              className="button secondary"
              onClick={() => edit("bus", b.id)}
            >
              {b.status === "Draft"
                ? "Continue registration"
                : "Edit / renew documents"}
            </button>
            <button
              className="button primary"
              disabled={
                !!problems.length ||
                !staffEligible(state.staff.find((s) => s.id === b.driver)) ||
                !staffEligible(state.staff.find((s) => s.id === b.attendant)) ||
                b.status === "Approved" ||
                !b.photo
              }
              onClick={() =>
                change(
                  (d) =>
                    (d.buses.find((x) => x.id === b.id)!.status = "Approved"),
                  "Vehicle operationally approved",
                  b.id,
                  "Required documents valid and verified; assigned staff eligible",
                )
              }
            >
              <ShieldCheck size={16} />
              Approve for operation
            </button>
          </div>
        )}
      </>
    );
  }
  if (kind === "route") {
    const r = state.routes.find((x) => x.id === id);
    if (!r) return <Empty />;
    return (
      <>
        <h2>{r.name}</h2>
        <p className="muted">
          {r.session} · {r.stops.length} stops
        </p>
        <MapView active={r.id} />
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
        {!platform && (
          <div className="form-footer">
            <button
              className="button secondary"
              onClick={() => edit("route", r.id)}
            >
              Edit ordered stops
            </button>
          </div>
        )}
      </>
    );
  }
  if (kind === "trip") {
    const t = state.trips.find((x) => x.id === id);
    if (!t) return <Empty />;
    const gate = tripIssues(t, state, true);
    const completed = t.status === "Completed";
    const active = ["Active", "Interrupted"].includes(t.status);
    const update = (fn: (t: Trip) => void, action: string, notes: string) =>
      change(
        (d) => {
          const trip = d.trips.find((x) => x.id === t.id)!;
          fn(trip);
          if (trip.status === "Completed" && !trip.routeSnapshot)
            trip.routeSnapshot = structuredClone(
              d.routes.find((r) => r.id === trip.route),
            );
          trip.history.push(
            `${new Date().toLocaleTimeString("en-IN", { hour: "2-digit", minute: "2-digit" })} · ${notes}`,
          );
        },
        action,
        t.id,
        notes,
      );
    const confirmation = (person: "driver" | "attendant", end = false) => {
      const key = end
        ? person === "driver"
          ? "driverEnded"
          : "attendantEnded"
        : person === "driver"
          ? "driverConfirmed"
          : "attendantConfirmed";
      const other = end
        ? person === "driver"
          ? t.attendantEnded
          : t.driverEnded
        : person === "driver"
          ? t.attendantConfirmed
          : t.driverConfirmed;
      update(
        (a) => {
          a[key] = true;
          if (end) {
            if (other) {
              a.status = "Completed";
              a.connected = false;
            } else if (person === "driver") a.status = "Pending Completion";
          } else if (other && !gate.length) a.status = "Ready to Start";
        },
        `${person === "driver" ? "Driver" : "Attendant"} ${end ? "completion" : "presence"} confirmed (simulated)`,
        `${name(t[person])} independently confirmed ${end ? "completion" : "presence"}; ${end && other ? "simulated tracking stopped; parent completion notice recorded" : "separate staff action"}`,
      );
    };
    return (
      <>
        <div className="section-row">
          <div>
            <h2>
              {t.routeSnapshot?.name ??
                state.routes.find((r) => r.id === t.route)?.name}
            </h2>
            <p className="muted">
              {t.date} · {t.departure} → {t.arrival}
            </p>
          </div>
          <Badge>{t.status}</Badge>
        </div>
        <dl className="details-grid four">
          <div>
            <dt>Vehicle</dt>
            <dd>{t.bus}</dd>
          </div>
          <div>
            <dt>Driver</dt>
            <dd>{name(t.driver)}</dd>
          </div>
          <div>
            <dt>Attendant</dt>
            <dd>{name(t.attendant)}</dd>
          </div>
          <div>
            <dt>Operational status</dt>
            <dd>{t.operational}</dd>
          </div>
        </dl>
        <div className="callout info">
          <Info size={18} />
          <span>
            {state.remote
              ? active
                ? "Trip tracking is enabled. Only received device GPS samples are shown below; stale positions retain their capture time."
                : completed
                  ? "This trip is complete. Location sharing has stopped."
                  : "Tracking starts when the assigned driver starts the trip."
              : active
                ? "Simulated bus tracking is active."
                : completed
                  ? "Trip completed. Simulated location sharing has stopped."
                  : "Simulated location sharing is stopped."}{" "}
            {!state.remote && active
              ? t.connected
                ? "Connected simulation · last update 07:42"
                : "Connection lost · last known position 07:38"
              : ""}
          </span>
        </div>
        {active && <MapView active={t.route} stale={!t.connected} />}
        {!state.remote &&
          !platform &&
          !completed &&
          t.status !== "Cancelled" && (
            <>
              <h3>Staff confirmation simulation</h3>
              <p className="muted small-text">
                Each button represents a separate staff member's action. A
                school administrator does not substitute for either
                confirmation.
              </p>
              {["Scheduled", "Ready to Start"].includes(t.status) && (
                <>
                  <div className="confirmation-grid">
                    <button
                      className={`confirmation ${t.driverConfirmed ? "confirmed" : ""}`}
                      disabled={t.driverConfirmed}
                      onClick={() => confirmation("driver")}
                    >
                      <UserCheck size={23} />
                      <strong>Driver presence</strong>
                      <span>{name(t.driver)}</span>
                      <small>
                        {t.driverConfirmed
                          ? "Independently confirmed"
                          : "Simulate driver confirmation"}
                      </small>
                    </button>
                    <button
                      className={`confirmation ${t.attendantConfirmed ? "confirmed" : ""}`}
                      disabled={t.attendantConfirmed}
                      onClick={() => confirmation("attendant")}
                    >
                      <UserCheck size={23} />
                      <strong>Attendant presence</strong>
                      <span>{name(t.attendant)}</span>
                      <small>
                        {t.attendantConfirmed
                          ? "Independently confirmed"
                          : "Simulate attendant confirmation"}
                      </small>
                    </button>
                  </div>
                  {gate.length > 0 && (
                    <div className="callout danger">
                      <TriangleAlert size={18} />
                      <div>
                        {gate.map((x) => (
                          <p key={x}>{x}</p>
                        ))}
                      </div>
                    </div>
                  )}
                  <button
                    className="button primary"
                    disabled={
                      !t.driverConfirmed ||
                      !t.attendantConfirmed ||
                      !!gate.length
                    }
                    onClick={() =>
                      update(
                        (a) => {
                          a.status = "Active";
                          a.connected = true;
                        },
                        "Trip started (simulated)",
                        "Driver started after both independent confirmations; simulated tracking began; parent start notice recorded",
                      )
                    }
                  >
                    Simulate driver starting trip
                    <ArrowRight size={16} />
                  </button>
                </>
              )}
              {(active || t.status === "Pending Completion") && (
                <>
                  <div className="confirmation-grid">
                    <button
                      className={`confirmation ${t.driverEnded ? "confirmed" : ""}`}
                      disabled={t.driverEnded}
                      onClick={() => confirmation("driver", true)}
                    >
                      <CheckCircle2 size={23} />
                      <strong>Driver End Trip</strong>
                      <span>{name(t.driver)}</span>
                      <small>
                        {t.driverEnded
                          ? "Driver completion recorded"
                          : "Simulate driver ending trip"}
                      </small>
                    </button>
                    <button
                      className={`confirmation ${t.attendantEnded ? "confirmed" : ""}`}
                      disabled={t.attendantEnded}
                      onClick={() => confirmation("attendant", true)}
                    >
                      <CheckCircle2 size={23} />
                      <strong>Attendant completion</strong>
                      <span>{name(t.attendant)}</span>
                      <small>
                        {t.attendantEnded
                          ? "Attendant completion recorded"
                          : "Simulate attendant confirmation"}
                      </small>
                    </button>
                  </div>
                  {t.status === "Pending Completion" && (
                    <>
                      <div className="callout">
                        Trip is pending completion. A school administrator may
                        resolve a missing confirmation with a recorded reason.
                      </div>
                      {reasonField("Administrator intervention reason")}
                      <button
                        className="button secondary"
                        disabled={!reason.trim()}
                        onClick={() =>
                          update(
                            (a) => {
                              a.status = "Completed";
                              a.connected = false;
                            },
                            "Pending completion resolved by administrator",
                            `Administrator intervention: ${reason}; missing independent confirmation retained in history; simulated tracking stopped`,
                          )
                        }
                      >
                        Resolve pending completion
                      </button>
                    </>
                  )}
                  {active && (
                    <div className="form-footer wrap">
                      <button
                        className="button secondary"
                        onClick={() =>
                          update(
                            (a) => (a.connected = !a.connected),
                            t.connected
                              ? "GPS connection lost (simulated)"
                              : "GPS connection restored (simulated)",
                            t.connected
                              ? "Connection lost; last known location and timestamp retained"
                              : "Reconnected; buffered location sequence synchronized in simulation",
                          )
                        }
                      >
                        {t.connected ? (
                          <WifiOff size={16} />
                        ) : (
                          <Wifi size={16} />
                        )}
                        Simulate{" "}
                        {t.connected ? "connection loss" : "reconnection"}
                      </button>
                      <button
                        className="button secondary"
                        onClick={() =>
                          update(
                            (a) => {
                              a.status =
                                t.status === "Interrupted"
                                  ? "Active"
                                  : "Interrupted";
                              a.operational =
                                t.status === "Interrupted"
                                  ? "On Schedule"
                                  : "Trip Interrupted";
                            },
                            t.status === "Interrupted"
                              ? "Trip resumed"
                              : "Trip interrupted",
                            "School follow-up recorded; staff and vehicle eligibility remain required",
                          )
                        }
                      >
                        {t.status === "Interrupted"
                          ? "Resume trip"
                          : "Interrupt trip"}
                      </button>
                    </div>
                  )}
                </>
              )}
              {["Scheduled", "Ready to Start"].includes(t.status) && (
                <div className="form-footer">
                  <button
                    className="button secondary"
                    onClick={() => edit("trip", t.id)}
                  >
                    Edit schedule
                  </button>
                  <button
                    className="button danger-button"
                    onClick={() =>
                      update(
                        (a) => {
                          a.status = "Cancelled";
                          a.connected = false;
                        },
                        "Trip cancelled",
                        "School cancelled trip; simulated cancellation notice recorded for affected approved parents",
                      )
                    }
                  >
                    Cancel trip
                  </button>
                </div>
              )}
            </>
          )}
        {state.remote &&
          !platform &&
          !completed &&
          t.status !== "Cancelled" && (
            <>
              <h3>Crew confirmations</h3>
              <p className="muted small-text">
                Presence, trip start and completion are recorded independently
                by the assigned driver and attendant in the Android app.
              </p>
              <div className="confirmation-grid">
                <div
                  className={`confirmation ${t.driverConfirmed ? "confirmed" : ""}`}
                >
                  <UserCheck size={23} />
                  <strong>Driver · {name(t.driver)}</strong>
                  <small>
                    {t.driverEnded
                      ? "Completion confirmed"
                      : t.driverConfirmed
                        ? "Presence confirmed"
                        : "Awaiting driver presence"}
                  </small>
                </div>
                <div
                  className={`confirmation ${t.attendantConfirmed ? "confirmed" : ""}`}
                >
                  <UserCheck size={23} />
                  <strong>Attendant · {name(t.attendant)}</strong>
                  <small>
                    {t.attendantEnded
                      ? "Completion confirmed"
                      : t.attendantConfirmed
                        ? "Presence confirmed"
                        : "Awaiting attendant presence"}
                  </small>
                </div>
              </div>
              {t.status === "Pending Completion" && (
                <>
                  {reasonField("Administrator intervention reason")}
                  <button
                    className="button primary"
                    disabled={!reason.trim()}
                    onClick={() =>
                      update(
                        (a) => {
                          a.status = "Completed";
                          a.connected = false;
                        },
                        "Pending completion resolved by administrator",
                        reason,
                      )
                    }
                  >
                    Resolve pending completion
                  </button>
                </>
              )}
              {["Scheduled", "Ready to Start"].includes(t.status) && (
                <div className="form-footer">
                  <button
                    className="button secondary"
                    onClick={() => edit("trip", t.id)}
                  >
                    Edit schedule
                  </button>
                  <button
                    className="button danger-button"
                    onClick={() =>
                      update(
                        (a) => {
                          a.status = "Cancelled";
                          a.connected = false;
                        },
                        "Trip cancelled",
                        "Cancelled by school administrator",
                      )
                    }
                  >
                    Cancel trip
                  </button>
                </div>
              )}
              {t.status === "Active" && (
                <>
                  {reasonField("Trip interruption reason")}
                  <button
                    className="button secondary"
                    disabled={!reason.trim()}
                    onClick={() =>
                      update(
                        (a) => {
                          a.status = "Interrupted";
                        },
                        "Trip interrupted",
                        reason,
                      )
                    }
                  >
                    Interrupt trip
                  </button>
                </>
              )}
              {t.status === "Interrupted" && (
                <div className="callout">
                  Only the assigned driver can resume this trip after checking
                  vehicle and crew readiness.
                </div>
              )}
            </>
          )}
        {t.routeSnapshot && (
          <div className="history">
            <h3>Historical route snapshot</h3>
            <p className="muted small-text">
              {t.routeSnapshot.stops
                .map((s) => `${s.time} · ${s.name}`)
                .join(" → ")}
            </p>
          </div>
        )}
        {history(t.history)}
      </>
    );
  }
  if (kind === "notice") {
    const n = state.notices.find((x) => x.id === id);
    if (!n) return <Empty />;
    return (
      <>
        <div className="section-row">
          <h2>{n.title}</h2>
          <Badge>{n.status}</Badge>
        </div>
        <p className="muted">
          {state.config.schoolName} · {n.time}
        </p>
        <div className="notice-body">{n.message}</div>
        <p>
          <strong>Parent audience:</strong> {n.audience}
        </p>
        {!platform && (
          <>
            <div className="form-footer">
              <button
                className="button secondary"
                onClick={() => edit("notice", n.id)}
              >
                Edit announcement
              </button>
              <button
                className="button primary"
                disabled={n.status === "Published"}
                onClick={() =>
                  change(
                    (d) => {
                      const a = d.notices.find((x) => x.id === n.id)!;
                      a.status = "Published";
                      a.history.push(
                        "Published by Dr. Meera Nair; simulated notification recorded for relevant approved parents",
                      );
                    },
                    "Announcement published",
                    n.id,
                    `Audience: ${n.audience}; local notification simulation`,
                  )
                }
              >
                <Send size={16} />
                Publish to approved parents
              </button>
            </div>
            {n.status === "Published" && (
              <>
                {reasonField("Withdrawal reason")}
                <button
                  className="button danger-button"
                  disabled={!reason.trim()}
                  onClick={() =>
                    change(
                      (d) => {
                        const a = d.notices.find((x) => x.id === n.id)!;
                        a.status = "Withdrawn";
                        a.history.push(
                          `Withdrawn by Dr. Meera Nair: ${reason}`,
                        );
                      },
                      "Announcement withdrawn",
                      n.id,
                      reason,
                    )
                  }
                >
                  Withdraw announcement
                </button>
              </>
            )}
          </>
        )}
        {history(n.history)}
      </>
    );
  }
  if (kind === "incident") {
    const i = state.incidents.find((x) => x.id === id);
    if (!i) return <Empty />;
    return (
      <>
        <div className="section-row">
          <h2>{i.category}</h2>
          <Badge>{i.status}</Badge>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Vehicle / trip</dt>
            <dd>
              {i.bus} · {i.trip}
            </dd>
          </div>
          <div>
            <dt>Reporter / timestamp</dt>
            <dd>
              {i.reporter}
              <small>{i.time}</small>
            </dd>
          </div>
          <div>
            <dt>Responsible person</dt>
            <dd>{i.owner}</dd>
          </div>
          <div>
            <dt>Description</dt>
            <dd>{i.description}</dd>
          </div>
        </dl>
        {i.resolution && (
          <div className="callout success">
            <CheckCircle2 size={18} />
            <span>{i.resolution}</span>
          </div>
        )}
        {!platform && i.status !== "Resolved" && (
          <>
            {reasonField("Operational update / resolution details")}
            <div className="form-footer">
              <button
                className="button secondary"
                disabled={!!state.remote || !reason.trim()}
                title={
                  state.remote
                    ? "Reports are retained as submitted; record a resolution below."
                    : undefined
                }
                onClick={() =>
                  change(
                    (d) => {
                      const a = d.incidents.find((x) => x.id === i.id)!;
                      a.status = "In Progress";
                      a.history.push(
                        `School update: ${reason}; parent notification simulated`,
                      );
                    },
                    "Incident update published",
                    i.id,
                    reason,
                  )
                }
              >
                Record update
              </button>
              <button
                className="button primary"
                disabled={!reason.trim()}
                onClick={() =>
                  change(
                    (d) => {
                      const a = d.incidents.find((x) => x.id === i.id)!;
                      a.status = "Resolved";
                      a.resolution = reason;
                      a.history.push(`Resolved by Dr. Meera Nair: ${reason}`);
                    },
                    "Incident resolved",
                    i.id,
                    reason,
                  )
                }
              >
                <Check size={16} />
                Resolve incident
              </button>
            </div>
          </>
        )}
        {history(i.history)}
      </>
    );
  }
  if (kind === "record") {
    const r = state.records.find((x) => x.id === id);
    if (!r) return <Empty />;
    return (
      <>
        <div className="section-row">
          <h2>
            {r.type} record · {r.bus}
          </h2>
          <Badge>{r.status}</Badge>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Date</dt>
            <dd>{r.date}</dd>
          </div>
          <div>
            <dt>Odometer</dt>
            <dd>{r.odometer} km</dd>
          </div>
          <div>
            <dt>Details</dt>
            <dd>{r.detail}</dd>
          </div>
          {r.type === "Fuel" && (
            <div>
              <dt>Manual fuel entry</dt>
              <dd>
                {r.quantity} litres · ₹{r.cost}
              </dd>
            </div>
          )}
        </dl>
        {!platform && !state.remote && (
          <div className="form-footer">
            <button
              className="button secondary"
              onClick={() => edit("record", r.id)}
            >
              Edit record
            </button>
            {r.status === "Scheduled" && (
              <button
                className="button primary"
                onClick={() =>
                  change(
                    (d) =>
                      (d.records.find((x) => x.id === r.id)!.status =
                        "Completed"),
                    "Maintenance service completed",
                    r.id,
                    r.detail,
                  )
                }
              >
                Mark completed
              </button>
            )}
          </div>
        )}
      </>
    );
  }
  if (kind === "school") {
    const s = state.schools.find((x) => x.id === id);
    if (!s) return <Empty />;
    return (
      <>
        <div className="detail-hero">
          <span className="table-icon large">
            <SchoolIcon size={30} />
          </span>
          <div>
            <h2>{s.name}</h2>
            <p>
              {s.id} · {s.city}
            </p>
          </div>
          <Badge>{s.status}</Badge>
        </div>
        <dl className="details-grid">
          <div>
            <dt>Initial / primary administrator</dt>
            <dd>{s.contact}</dd>
          </div>
          <div>
            <dt>Invited email</dt>
            <dd>{s.email}</dd>
          </div>
          <div>
            <dt>Onboarding</dt>
            <dd>
              {s.onboarded
                ? "Completed · contact and school profile verified in demo"
                : "Pending administrator contact verification and school profile"}
            </dd>
          </div>
          <div>
            <dt>Invitation</dt>
            <dd>Local preview · single use · 48-hour expiry</dd>
          </div>
        </dl>
        {!s.onboarded && (!state.remote || s.isDemo) && (
          <div className="callout">
            Demo invitation for {s.email}: accept the invitation, verify contact
            with the demo OTP, set a password and complete the school profile.
            No message has been sent.
          </div>
        )}
        {platform && (
          <>
            <div className="form-footer wrap">
              {!s.onboarded && (!state.remote || s.isDemo) && (
                <button
                  className="button secondary"
                  onClick={() =>
                    change(
                      (d) => {
                        const a = d.schools.find((x) => x.id === s.id)!;
                        a.onboarded = true;
                        a.status = "Onboarding Complete";
                      },
                      "School onboarding completed (simulated)",
                      s.id,
                      "Invitation accepted; contact verified with demo OTP; password and school profile completed",
                    )
                  }
                >
                  {state.remote
                    ? "Complete demo school onboarding"
                    : "Simulate complete invitation onboarding"}
                </button>
              )}
              <button
                className="button primary"
                disabled={
                  !s.onboarded ||
                  s.status === "Active" ||
                  s.status === "Suspended"
                }
                onClick={() =>
                  change(
                    (d) =>
                      (d.schools.find((x) => x.id === s.id)!.status = "Active"),
                    "School activated",
                    s.id,
                    "Activation allowed after complete onboarding",
                  )
                }
              >
                Activate school
              </button>
            </div>
            {reasonField(
              s.status === "Suspended"
                ? "Reactivation reason"
                : "Suspension reason",
            )}
            <button
              className={`button ${s.status === "Suspended" ? "primary" : "danger-button"}`}
              disabled={
                !reason.trim() || (!s.onboarded && s.status !== "Suspended")
              }
              onClick={() =>
                change(
                  (d) =>
                    (d.schools.find((x) => x.id === s.id)!.status =
                      s.status === "Suspended" ? "Active" : "Suspended"),
                  s.status === "Suspended"
                    ? "School reactivated"
                    : "School suspended",
                  s.id,
                  reason,
                )
              }
            >
              {s.status === "Suspended"
                ? "Reactivate school"
                : "Suspend school operations"}
            </button>
          </>
        )}
      </>
    );
  }
  return <Empty />;
}
