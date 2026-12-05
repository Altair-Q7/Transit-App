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
export function SettingsForm({
  state,
  change,
}: {
  state: State;
  change: Change;
}) {
  const [form, setForm] = useState(state.config);
  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        change(
          (d) => {
            d.config = form;
            d.schools[0].name = form.schoolName;
          },
          "School profile updated",
          "SCH-DEMO-001",
        );
      }}
    >
      <h2>School profile</h2>
      <p className="muted">
        Institution details used in your transportation workspace.
      </p>
      <div className="school-profile-banner">
        <SchoolIcon size={32} />
        <div>
          <strong>{state.config.schoolName}</strong>
          <small>
            {state.schools[0].id} ·{" "}
            {state.remote
              ? state.remote.user.isDemo
                ? "Permanent demo school"
                : "Connected school"
              : "Fictional demonstration organisation"}
          </small>
        </div>
        <Badge>Active</Badge>
      </div>
      <div className="form-grid">
        <Field label="School name">
          <input
            required
            value={form.schoolName}
            onChange={(e) => setForm({ ...form, schoolName: e.target.value })}
          />
        </Field>
        <Field label="Transport email">
          <input
            type="email"
            required
            value={form.email}
            onChange={(e) => setForm({ ...form, email: e.target.value })}
          />
        </Field>
        <Field label="School contact">
          <input
            required
            value={form.phone}
            onChange={(e) => setForm({ ...form, phone: e.target.value })}
          />
        </Field>
        <Field label="Address">
          <input
            required
            value={form.address}
            onChange={(e) => setForm({ ...form, address: e.target.value })}
          />
        </Field>
      </div>
      <div className="form-footer">
        <span className="muted small-text">
          {state.remote
            ? "Changes are validated and stored on the server."
            : "Changes stay in this browser."}
        </span>
        <button className="button primary" type="submit">
          Save school profile
        </button>
      </div>
    </form>
  );
}
export function Preferences({
  state,
  change,
  type,
}: {
  state: State;
  change: Change;
  type: string;
}) {
  const [config, setConfig] = useState(state.config);
  return (
    <form
      onSubmit={(e) => {
        e.preventDefault();
        change(
          (d) => (d.config = config),
          "School preferences updated",
          "SCH-DEMO-001",
          type,
        );
      }}
    >
      <h2>
        {type === "notifications"
          ? "Notification preferences"
          : "Operating preferences"}
      </h2>
      <p className="muted">
        Configure local practices within mandatory platform safeguards.
      </p>
      {type === "notifications" ? (
        <>
          <h3>
            {state.remote
              ? "Notification channel preferences"
              : "Simulated notification channels"}
          </h3>
          {["In-app", "Email", "SMS", "WhatsApp"].map((c) => (
            <label className="checkbox-row" key={c}>
              <input
                type="checkbox"
                checked={config.channels.includes(c)}
                onChange={(e) =>
                  setConfig({
                    ...config,
                    channels: e.target.checked
                      ? [...config.channels, c]
                      : config.channels.filter((x) => x !== c),
                  })
                }
              />
              <span>
                <strong>{c}</strong>
                <small>
                  {c === "In-app"
                    ? state.remote
                      ? "Notifications in approved school accounts"
                      : "Local demonstration notification history"
                    : "Preference only · no service connected"}
                </small>
              </span>
            </label>
          ))}
          <Field label="Document reminder lead days">
            <input
              required
              pattern="[0-9, ]+"
              value={config.reminders}
              onChange={(e) =>
                setConfig({ ...config, reminders: e.target.value })
              }
            />
          </Field>
        </>
      ) : (
        <>
          <div className="form-grid">
            <Field label="Display language preference">
              <select
                value={config.language}
                onChange={(e) =>
                  setConfig({ ...config, language: e.target.value })
                }
              >
                <option>English</option>
                <option>Malayalam</option>
                <option>Hindi</option>
              </select>
              <small>Saved preference; demo interface remains English.</small>
            </Field>
            <Field label="Distance units">
              <select
                value={config.units}
                onChange={(e) =>
                  setConfig({ ...config, units: e.target.value })
                }
              >
                <option>Kilometres</option>
                <option>Miles</option>
              </select>
              <small>
                Saved preference; sample operational records use km.
              </small>
            </Field>
            <Field label="Pending completion reminder (minutes)">
              <input
                type="number"
                min={5}
                max={240}
                required
                value={config.pendingReminder}
                onChange={(e) =>
                  setConfig({ ...config, pendingReminder: e.target.value })
                }
              />
            </Field>
          </div>
          <h3>Vehicle document checklist</h3>
          <p className="muted small-text">
            Illustrative jurisdiction configuration. Production checklist
            requires separate validation. Mandatory eligibility checks cannot be
            overridden through approval.
          </p>
          {config.mandatoryDocs.map((d) => (
            <div className="checkbox-row" key={d}>
              <ShieldCheck size={18} />
              <span>
                <strong>{d}</strong>
                <small>
                  Required by this school's current demonstration checklist
                </small>
              </span>
              <Badge>Required</Badge>
            </div>
          ))}
          <Field label="Add a jurisdiction-specific document requirement">
            <input
              placeholder="Type a document name, then press Add"
              id="custom-document"
            />
          </Field>
          <button
            type="button"
            className="button secondary small"
            onClick={() => {
              const el =
                document.querySelector<HTMLInputElement>("#custom-document");
              const v = el?.value.trim();
              if (v && !config.mandatoryDocs.includes(v)) {
                setConfig({
                  ...config,
                  mandatoryDocs: [...config.mandatoryDocs, v],
                });
                if (el) el.value = "";
              }
            }}
          >
            <Plus size={15} />
            Add requirement
          </button>
        </>
      )}
      <div className="form-footer">
        <span className="muted small-text">
          No external services are connected.
        </span>
        <button className="button primary" type="submit">
          Save preferences
        </button>
      </div>
    </form>
  );
}
