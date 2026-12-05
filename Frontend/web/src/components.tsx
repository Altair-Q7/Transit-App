import { useBackend } from "./api/context";
import { useEffect, useRef, lazy, Suspense, type ReactNode } from "react";
import {
  BusFront,
  Check,
  ChevronRight,
  MapPin,
  X,
  ArrowUpRight,
} from "lucide-react";
const ConnectedMap = lazy(() => import("./ConnectedMap"));
export function Brand({ compact = false }: { compact?: boolean }) {
  return (
    <div className="brand">
      <svg width="37" height="43" viewBox="0 0 37 43" aria-hidden="true">
        <path
          d="M31 6C13-1 4 9 10 17c4 5 19 4 16 11-2 5-12 7-22 10"
          fill="none"
          stroke="#ffc400"
          strokeWidth="8"
        />
        <path
          d="M28 6C14 4 9 10 14 15M22 26c-2 4-8 5-14 8"
          stroke="#fff6ca"
          fill="none"
          strokeDasharray="3 3"
        />
        <rect
          x="15"
          y="7"
          width="15"
          height="11"
          rx="3"
          fill="#ffc400"
          stroke="#1f252a"
        />
        <path d="M18 10h9v4h-9" stroke="#1f252a" strokeWidth="2" />
        <circle cx="18" cy="18" r="2" fill="#ffc400" />
        <circle cx="27" cy="18" r="2" fill="#ffc400" />
      </svg>
      {!compact && (
        <span>
          Sarathy<span className="brand-dot">.</span>
        </span>
      )}
    </div>
  );
}
export function Badge({ children }: { children: ReactNode }) {
  const text = String(children);
  const tone =
    /Verified|Approved|Active|Published|Completed|Passed|Resolved|Ready|On Schedule/.test(
      text,
    )
      ? "green"
      : /Blocked|Rejected|Expired|Suspended|Cancelled|Breakdown/.test(text)
        ? "red"
        : /Pending|Submitted|Review|Delayed|Scheduled|Draft|Interrupted|Not Uploaded/.test(
              text,
            )
          ? "amber"
          : "neutral";
  return (
    <span className={`badge ${tone}`}>
      <span />
      {children}
    </span>
  );
}
export function Modal({
  title,
  subtitle,
  children,
  onClose,
  wide = false,
}: {
  title: string;
  subtitle?: string;
  children: ReactNode;
  onClose: () => void;
  wide?: boolean;
}) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const previous = document.activeElement as HTMLElement;
    const el = ref.current;
    el?.querySelector<HTMLElement>("input,button,select,textarea")?.focus();
    const listener = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
      if (e.key === "Tab" && el) {
        const a = Array.from(
          el.querySelectorAll<HTMLElement>(
            'button:not(:disabled),input:not(:disabled),select:not(:disabled),textarea:not(:disabled),[tabindex="0"]',
          ),
        );
        const first = a[0],
          last = a[a.length - 1];
        if (e.shiftKey && document.activeElement === first) {
          e.preventDefault();
          last?.focus();
        } else if (!e.shiftKey && document.activeElement === last) {
          e.preventDefault();
          first?.focus();
        }
      }
    };
    document.addEventListener("keydown", listener);
    document.body.style.overflow = "hidden";
    return () => {
      document.removeEventListener("keydown", listener);
      document.body.style.overflow = "";
      previous?.focus();
    };
  }, [onClose]);
  return (
    <div
      className="modal-backdrop"
      onMouseDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div
        className={`modal ${wide ? "wide" : ""}`}
        role="dialog"
        aria-modal="true"
        aria-label={title}
        ref={ref}
      >
        <div className="modal-heading">
          <div>
            <h2>{title}</h2>
            {subtitle && <p>{subtitle}</p>}
          </div>
          <button
            className="icon-button"
            onClick={onClose}
            aria-label="Close dialog"
          >
            <X size={20} />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}
export function Field({
  label,
  children,
  hint,
}: {
  label: string;
  children: ReactNode;
  hint?: string;
}) {
  return (
    <label className="field">
      <span>{label}</span>
      {children}
      {hint && <small>{hint}</small>}
    </label>
  );
}
export function Empty({
  title = "No matching records",
  text = "Try a different search or filter.",
  action,
}: {
  title?: string;
  text?: string;
  action?: ReactNode;
}) {
  return (
    <div className="empty">
      <MapPin size={30} />
      <h3>{title}</h3>
      <p>{text}</p>
      {action}
    </div>
  );
}
export function MapView({
  active = "route-1",
  onSelect,
  stale = false,
}: {
  active?: string;
  onSelect?: (r: string) => void;
  stale?: boolean;
}) {
  const backend = useBackend();
  if (backend)
    return (
      <Suspense
        fallback={
          <div className="map-status" role="status">
            Loading map tools…
          </div>
        }
      >
        <ConnectedMap active={active} onSelect={onSelect} />
      </Suspense>
    );
  return (
    <div className="map-wrap">
      <svg
        viewBox="0 0 760 390"
        className="route-map"
        role="img"
        aria-label="Illustrative local route map of Kochi; not live GPS"
      >
        <defs>
          <pattern
            id="lots"
            width="68"
            height="65"
            patternUnits="userSpaceOnUse"
          >
            <rect width="68" height="65" fill="#edf0e8" />
            <path d="M0 32h68M34 0v65" stroke="#fff" strokeWidth="7" />
            <rect x="7" y="6" width="15" height="17" rx="2" fill="#dce3d7" />
            <rect x="43" y="42" width="16" height="13" rx="2" fill="#e0e6db" />
          </pattern>
          <filter id="shadow">
            <feDropShadow dy="3" stdDeviation="4" floodOpacity=".14" />
          </filter>
        </defs>
        <rect width="760" height="390" fill="url(#lots)" />
        <path
          d="M0 40Q140 95 90 210T115 390h100Q148 240 188 160T192 0H0"
          fill="#d5e6d0"
        />
        <path
          d="M702 0q-120 110-55 212t-5 178h75q55-170 0-232T760 0"
          fill="#c5dfe8"
        />
        <path
          d="M-20 290C140 270 194 130 330 142S520 287 790 198"
          stroke="#d9dbce"
          fill="none"
          strokeWidth="26"
        />
        <path
          d="M-20 290C140 270 194 130 330 142S520 287 790 198"
          stroke="#fff"
          fill="none"
          strokeWidth="19"
        />
        <path
          d="M250-10Q270 100 360 175T400 410M510-10Q470 120 540 390"
          stroke="#fff"
          fill="none"
          strokeWidth="17"
        />
        <path
          d="M110 235C190 240 230 120 330 142S440 230 535 235"
          stroke="#d5a500"
          fill="none"
          strokeWidth="9"
          opacity=".23"
        />
        <path
          d="M110 235C190 240 230 120 330 142S440 230 535 235"
          stroke="#e6b100"
          fill="none"
          strokeWidth="5"
          strokeLinecap="round"
        />
        <path
          d="M260 65Q270 130 350 173T535 235"
          stroke="#6b8e7f"
          strokeWidth="4"
          strokeDasharray="8 6"
          fill="none"
        />
        <g fill="#788477" fontSize="11" fontFamily="sans-serif">
          <text x="80" y="125">
            EDAPPALLY
          </text>
          <text x="285" y="90">
            KOCHI
          </text>
          <text x="418" y="310">
            KAKKANAD
          </text>
          <text x="590" y="110">
            ILLUSTRATIVE RIVER
          </text>
        </g>
        <g fill="#fff" stroke="#b99423" strokeWidth="3">
          <circle cx="110" cy="235" r="6" />
          <circle cx="245" cy="160" r="6" />
          <circle cx="390" cy="178" r="6" />
        </g>
        <g transform="translate(535 235)" filter="url(#shadow)">
          <rect x="-25" y="-25" width="50" height="50" rx="14" fill="#20272b" />
          <path
            d="M-13 10V-8L0-16 13-8v18M-17 10h34M-4 10V0h8v10M-8-6h2m12 0h2"
            fill="none"
            stroke="#ffc400"
            strokeWidth="2.5"
          />
        </g>
        <text x="505" y="277" fill="#29372c" fontSize="12" fontWeight="bold">
          St. Carlos School
        </text>
      </svg>
      <button
        className={`map-bus bus-one ${active === "route-1" ? "selected" : ""}`}
        onClick={() => onSelect?.("route-1")}
        aria-label="Select Kakkanad bus"
      >
        <BusFront size={19} />
        <span>01</span>
      </button>
      <button
        className={`map-bus bus-two ${stale ? "stale" : ""} ${active === "route-2" ? "selected" : ""}`}
        onClick={() => onSelect?.("route-2")}
        aria-label="Select Edappally bus"
      >
        <BusFront size={19} />
        <span>02</span>
      </button>
      <div className="map-label">
        <span className="mock-dot" /> Illustrative map · simulated locations
      </div>
      <div className="map-scale">Not to scale</div>
    </div>
  );
}
export function MiniChart() {
  return (
    <div className="mini-chart">
      <div className="chart-labels">
        <span>12</span>
        <span>8</span>
        <span>4</span>
        <span>0</span>
      </div>
      <svg
        viewBox="0 0 680 150"
        preserveAspectRatio="none"
        role="img"
        aria-label="Illustrative completed trips during the last seven days"
      >
        <defs>
          <linearGradient id="chartfill" x1="0" y1="0" x2="0" y2="1">
            <stop stopColor="#ffc400" stopOpacity=".35" />
            <stop offset="1" stopColor="#ffc400" stopOpacity="0" />
          </linearGradient>
        </defs>
        {[20, 60, 100, 140].map((y) => (
          <path
            key={y}
            d={`M0 ${y}H680`}
            stroke="#edf0f1"
            strokeDasharray="4 4"
          />
        ))}
        <path
          d="M0 95Q45 105 100 70T210 80 320 45 430 55 540 20 680 30V150H0Z"
          fill="url(#chartfill)"
        />
        <path
          d="M0 95Q45 105 100 70T210 80 320 45 430 55 540 20 680 30"
          fill="none"
          stroke="#e9b400"
          strokeWidth="3"
        />
        {[
          [0, 95],
          [100, 70],
          [210, 80],
          [320, 45],
          [430, 55],
          [540, 20],
          [680, 30],
        ].map(([x, y]) => (
          <circle
            key={x}
            cx={x}
            cy={y}
            r="4"
            fill="#ffc400"
            stroke="#fff"
            strokeWidth="2"
          />
        ))}
      </svg>
      <div className="chart-days">
        {["Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Mon"].map((x) => (
          <span key={x}>{x}</span>
        ))}
      </div>
    </div>
  );
}
export function Steps({
  labels,
  current,
}: {
  labels: string[];
  current: number;
}) {
  return (
    <div className="steps">
      {labels.map((label, i) => (
        <div key={label} className={i + 1 <= current ? "done" : ""}>
          <span>{i + 1 < current ? <Check size={13} /> : i + 1}</span>
          <small>{label}</small>
          {i < labels.length - 1 && <ChevronRight size={13} />}
        </div>
      ))}
    </div>
  );
}
export function TextLink({
  children,
  onClick,
}: {
  children: ReactNode;
  onClick: () => void;
}) {
  return (
    <button className="text-link" onClick={onClick}>
      {children}
      <ArrowUpRight size={14} />
    </button>
  );
}
