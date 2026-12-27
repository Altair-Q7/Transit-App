import { ApiClient, type Challenge } from "./api/client";
import { OFFLINE_DEMO } from "./offline-demo";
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
export default function Login({
  onLogin,
  api,
}: {
  onLogin: (role: Role) => void | Promise<void>;
  api?: ApiClient | null;
}) {
  const [busy, setBusy] = useState(false);
  const [challenge, setChallenge] = useState<Challenge | null>(null);
  const [recoveryId, setRecoveryId] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const connectedLogin = async () => {
    setBusy(true);
    setError("");
    try {
      const result = await api!.login(email, password);
      if ("mfaRequired" in result) {
        setChallenge(result);
        setStage("otp");
      } else
        await onLogin(
          result.user.role === "superAdmin"
            ? "Platform Super Administrator"
            : "School Administrator",
        );
    } catch (e) {
      setError((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  const [role, setRole] = useState<Role>("School Administrator");
  const [stage, setStage] = useState("login");
  const [email, setEmail] = useState("admin@stcarlos.demo");
  const [password, setPassword] = useState("");
  const [otp, setOtp] = useState("");
  const [error, setError] = useState("");
  const [show, setShow] = useState(false);
  const expected =
    role === "School Administrator"
      ? "admin@stcarlos.demo"
      : "platform@sarathy.demo";
  return (
    <div className="login-shell">
      <section className="login-story">
        <Brand />
        <div className="login-story-copy">
          <span className="login-eyebrow">
            <span />
            SCHOOL TRANSPORTATION, SIMPLIFIED
          </span>
          <h1>
            Every journey.
            <br />A shared
            <br />
            <em>responsibility.</em>
          </h1>
          <p>
            Bring your school, your fleet and your families together. A little
            more clarity. A safer way forward.
          </p>
        </div>
        <div className="login-art">
          <svg viewBox="0 0 600 240" aria-hidden="true">
            <path
              d="M-60 240Q120-20 250 120T680 100"
              stroke="#343b3c"
              strokeWidth="100"
              fill="none"
            />
            <path
              d="M-60 240Q120-20 250 120T680 100"
              stroke="#626866"
              strokeWidth="2"
              strokeDasharray="18 14"
              fill="none"
            />
            <g transform="translate(220 74) rotate(14)">
              <rect width="172" height="86" rx="16" fill="#ffc400" />
              <rect
                x="12"
                y="12"
                width="28"
                height="37"
                rx="4"
                fill="#2d3838"
              />
              <rect
                x="47"
                y="12"
                width="28"
                height="37"
                rx="4"
                fill="#2d3838"
              />
              <rect
                x="82"
                y="12"
                width="28"
                height="37"
                rx="4"
                fill="#2d3838"
              />
              <rect
                x="117"
                y="12"
                width="42"
                height="37"
                rx="4"
                fill="#2d3838"
              />
              <path d="M10 61h150" stroke="#d6a300" strokeWidth="3" />
              <circle cx="35" cy="85" r="17" fill="#1d2526" />
              <circle cx="35" cy="85" r="8" fill="#89908d" />
              <circle cx="137" cy="85" r="17" fill="#1d2526" />
              <circle cx="137" cy="85" r="8" fill="#89908d" />
              <text
                x="64"
                y="76"
                fontSize="12"
                fill="#343b3c"
                fontWeight="bold"
              >
                SARATHY
              </text>
            </g>
            <g fill="#3e5044">
              <circle cx="80" cy="75" r="35" />
              <circle cx="510" cy="190" r="43" />
            </g>
          </svg>
        </div>
        <div className="login-story-foot">
          <ShieldCheck size={19} />
          <span>Safe journeys. Shared responsibility.</span>
          <span>© 2026 Sarathy</span>
        </div>
      </section>
      <section className="login-panel">
        <div className="login-mobile-brand">
          <Brand />
        </div>
        <span className="demo-pill">
          <span />
          {api
            ? "CONNECTED TRANSPORT WORKSPACE"
            : OFFLINE_DEMO ? "OFFLINE SCHOOL DEMO" : "LOCAL FRONTEND DEMONSTRATION"}
        </span>
        <div className="login-form-wrap">
          <span className="login-form-icon">
            {stage === "otp" ? (
              <ShieldCheck size={26} />
            ) : stage === "recovery" ? (
              <Mail size={26} />
            ) : (
              <LockKeyhole size={26} />
            )}
          </span>
          <h2>
            {stage === "otp"
              ? "One more step."
              : stage === "recovery"
                ? "Recover your access."
                : stage === "recovered"
                  ? "Check your contact."
                  : "Welcome back."}
          </h2>
          <p>
            {stage === "otp"
              ? api
                ? "Verify your administrator session."
                : "Verify your simulated administrator session."
              : stage === "recovery"
                ? "Enter your registered email or phone number."
                : stage === "recovered"
                  ? "If an account exists, recovery instructions would be sent."
                  : "Sign in to your transportation workspace."}
          </p>
          {stage === "login" && (
            <>
              <div className="login-role-tabs">
                {(
                  [
                    "School Administrator",
                    "Platform Super Administrator",
                  ] as Role[]
                ).map((r) => (
                  <button
                    key={r}
                    className={role === r ? "selected" : ""}
                    onClick={() => {
                      setRole(r);
                      setEmail(
                        r === "School Administrator"
                          ? "admin@stcarlos.demo"
                          : "platform@sarathy.demo",
                      );
                      setError("");
                    }}
                  >
                    {r === "School Administrator"
                      ? "School admin"
                      : "Platform admin"}
                  </button>
                ))}
              </div>
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  if (api) {
                    void connectedLogin();
                    return;
                  }
                  if (
                    (email !== expected &&
                      email !==
                        (role === "School Administrator"
                          ? "9000000001"
                          : "9000000000")) ||
                    password !== "Sarathy@123"
                  ) {
                    setError(
                      "Use the fictional demo account and password shown below.",
                    );
                    return;
                  }
                  setError("");
                  setStage("otp");
                }}
              >
                <Field label="Email or phone number">
                  <div className="input-icon">
                    <Mail size={17} />
                    <input
                      autoComplete="username"
                      required
                      value={email}
                      onChange={(e) => setEmail(e.target.value)}
                    />
                  </div>
                </Field>
                <Field label="Password">
                  <div className="input-icon">
                    <LockKeyhole size={17} />
                    <input
                      required
                      autoComplete="current-password"
                      type={show ? "text" : "password"}
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                    />
                    <button
                      type="button"
                      aria-label={show ? "Hide password" : "Show password"}
                      onClick={() => setShow(!show)}
                    >
                      <Eye size={17} />
                    </button>
                  </div>
                </Field>
                <button
                  type="button"
                  className="forgot-link"
                  onClick={() => {
                    setStage("recovery");
                    setError("");
                  }}
                >
                  Forgot password?
                </button>
                {error && (
                  <p className="form-error" role="alert">
                    {error}
                  </p>
                )}
                <button
                  className="button primary login-submit"
                  type="submit"
                  disabled={busy}
                >
                  Continue securely
                </button>
              </form>
              <div className="demo-credentials">
                <Info size={17} />
                <div>
                  <strong>
                    {api
                      ? "Permanent St. Carlos demo"
                      : "Try the fictional demo"}
                  </strong>
                  <p>
                    Password: <code>Sarathy@123</code> · Demo code:{" "}
                    <code>246810</code>
                  </p>
                  {!api && <p className="demo-account-address">{expected}</p>}
                  <button
                    onClick={() => {
                      setEmail(expected);
                      setPassword("Sarathy@123");
                    }}
                  >
                    Fill demo credentials <ArrowUpRight size={13} />
                  </button>
                </div>
              </div>
              <div className="invite-note">
                <Mail size={17} />
                <span>
                  {api
                    ? "Access is invitation only. Contact your administrator for an invitation."
                    : "Use either fictional administrator account. Both roles share the same saved school records in this browser."}
                </span>
              </div>
            </>
          )}
          {stage === "otp" && (
            <form
              onSubmit={async (e) => {
                e.preventDefault();
                if (api) {
                  setBusy(true);
                  setError("");
                  try {
                    const session = await api.verify(
                      challenge!.challengeId,
                      otp,
                    );
                    await onLogin(
                      session.user.role === "superAdmin"
                        ? "Platform Super Administrator"
                        : "School Administrator",
                    );
                  } catch (e) {
                    setError((e as Error).message);
                  } finally {
                    setBusy(false);
                  }
                  return;
                }
                if (otp !== "246810") {
                  setError("Enter the demonstration OTP: 246810");
                  return;
                }
                onLogin(role);
              }}
            >
              <Field
                label={
                  api
                    ? "Six-digit verification code"
                    : "Six-digit demonstration code"
                }
              >
                <input
                  className="otp-input"
                  inputMode="numeric"
                  pattern="[0-9]{6}"
                  maxLength={6}
                  required
                  value={otp}
                  onChange={(e) => setOtp(e.target.value)}
                  placeholder="000000"
                  autoComplete="one-time-code"
                />
              </Field>
              <div className="callout">
                {api ? (
                  challenge?.demoCode ? (
                    <>
                      St. Carlos testing code:{" "}
                      <strong>{challenge.demoCode}</strong>. This code is for
                      the permanent demo tenant.
                    </>
                  ) : (
                    "Enter the code issued for your registered account."
                  )
                ) : (
                  <>
                    No code was sent. Use <strong>246810</strong> to continue
                    this local demonstration.
                  </>
                )}
              </div>
              {error && (
                <p className="form-error" role="alert">
                  {error}
                </p>
              )}
              <button
                className="button primary login-submit"
                type="submit"
                disabled={busy}
              >
                Verify & open workspace
              </button>
              <button
                type="button"
                className="button text full"
                onClick={() => {
                  setStage("login");
                  setError("");
                }}
              >
                Back to sign in
              </button>
            </form>
          )}
          {stage === "recovery" && (
            <form
              onSubmit={async (e) => {
                e.preventDefault();
                if (api) {
                  setBusy(true);
                  setError("");
                  try {
                    const result = await api.recovery(email);
                    setRecoveryId(result.challengeId);
                    setStage("recovered");
                  } catch (e) {
                    setError((e as Error).message);
                  } finally {
                    setBusy(false);
                  }
                  return;
                }
                setStage("recovered");
              }}
            >
              <Field label="Email or phone number">
                <input
                  required
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                />
              </Field>
              <button className="button primary login-submit">
                {api ? "Request recovery code" : "Simulate recovery request"}
              </button>
              <button
                className="button text full"
                type="button"
                onClick={() => setStage("login")}
              >
                Back to sign in
              </button>
            </form>
          )}
          {error && ["recovery", "recovered"].includes(stage) && (
            <p className="form-error" role="alert">
              {error}
            </p>
          )}
          {stage === "recovered" && (
            <>
              <div className="callout">
                {api ? (
                  "If this account exists, a recovery code has been prepared. The delivery provider must be configured for real accounts; demo credentials are available above."
                ) : (
                  <>
                    Recovery is simulated. No email or SMS has been sent. Demo
                    access remains <code>Sarathy@123</code>.
                  </>
                )}
              </div>
              {api && (
                <form
                  onSubmit={async (e) => {
                    e.preventDefault();
                    setBusy(true);
                    setError("");
                    try {
                      await api.request("/auth/recovery/confirm", {
                        method: "POST",
                        body: JSON.stringify({
                          challengeId: recoveryId,
                          code: otp,
                          password: newPassword,
                        }),
                      });
                      setStage("login");
                      setPassword("");
                      setOtp("");
                    } catch (e) {
                      setError((e as Error).message);
                    } finally {
                      setBusy(false);
                    }
                  }}
                >
                  <Field label="Recovery code">
                    <input
                      required
                      value={otp}
                      inputMode="numeric"
                      pattern="[0-9]{6}"
                      onChange={(e) => setOtp(e.target.value)}
                    />
                  </Field>
                  <Field label="New password">
                    <input
                      required
                      type="password"
                      minLength={8}
                      autoComplete="new-password"
                      value={newPassword}
                      onChange={(e) => setNewPassword(e.target.value)}
                    />
                  </Field>
                  <button className="button primary full" disabled={busy}>
                    Set new password
                  </button>
                </form>
              )}
              <button
                className="button secondary full"
                onClick={() => setStage("login")}
              >
                Back to sign in
              </button>
            </>
          )}
        </div>
        <div className="login-disclaimer">
          <Shield size={14} />
          <span>
            {api
              ? "School access is validated by Sarathy. Demo school data persists on the server."
              : "Fictional data · browser storage only · no live services"}
          </span>
        </div>
      </section>
    </div>
  );
}
