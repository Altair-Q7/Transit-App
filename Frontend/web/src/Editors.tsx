import { rememberFile, pendingFiles } from "./api/client";
import { schoolTime } from "./api/workspace";
import { lazy, Suspense } from "react";
const RouteMapEditor = lazy(() =>
  import("./ConnectedMap").then((m) => ({ default: m.RouteMapEditor })),
);
import { useState, type FormEvent } from "react";
import {
  AlertTriangle,
  ArrowLeft,
  ArrowRight,
  Check,
  Plus,
  Trash2,
  Upload,
} from "lucide-react";
import { Field, Steps } from "./components";
import {
  DEMO_DATE,
  DOC_TYPES,
  staffEligible,
  generateTripOccurrences,
  tripIssues,
  vehicleIssues,
  type State,
  type Staff,
  type Bus,
  type Route,
  type Trip,
  type Student,
  type Notice,
  type Incident,
  type RecordEntry,
  type School,
} from "./model";
export type EditorKind =
  | "student"
  | "staff"
  | "bus"
  | "route"
  | "trip"
  | "notice"
  | "incident"
  | "record"
  | "school"
  | "admin";
export type Change = (
  fn: (draft: State) => void,
  action: string,
  record: string,
  detail?: string,
) => boolean | Promise<boolean>;
export function Editor({
  kind,
  id,
  state,
  change,
  onClose,
}: {
  kind: EditorKind;
  id?: string;
  state: State;
  change: Change;
  onClose: () => void;
}) {
  const collection = (
    {
      student: "students",
      staff: "staff",
      bus: "buses",
      route: "routes",
      trip: "trips",
      notice: "notices",
      incident: "incidents",
      record: "records",
      school: "schools",
      admin: "admins",
    } as const
  )[kind];
  const current = (state[collection] as { id: string }[]).find(
    (x) => x.id === id,
  );
  const defaults: Record<EditorKind, unknown> = {
    student: {
      id: "",
      name: "",
      className: "",
      parent: "",
      email: "",
      phone: "",
      route: state.routes[0]?.id ?? "",
      stop: state.routes[0]?.stops[0]?.name ?? "",
      status: "Invited",
    },
    staff: {
      id: "",
      name: "",
      role: "Driver",
      email: "",
      phone: "",
      status: "Not Submitted",
      licence: "",
      expiry: "",
      document: "",
    },
    bus: {
      id: "",
      reg: "",
      model: "",
      manufacturer: "",
      capacity: 40,
      year: "2026",
      chassis: "",
      engine: "",
      owner: "School owned",
      driver: "",
      attendant: "",
      status: "Draft",
      docs: state.config.mandatoryDocs.map((type) => ({
        type,
        number: "",
        issue: "",
        expiry: "",
        file: "",
        status: "Not Uploaded",
      })),
      photo: "",
      stage: 1,
    },
    route: {
      id: "",
      name: "",
      session: "Morning",
      stops: [{ name: "", time: "07:15", location: "" }],
    },
    trip: {
      id: "",
      route: state.routes[0]?.id ?? "",
      bus: state.buses[0]?.id ?? "",
      driver: state.staff.find((s) => s.role === "Driver")?.id ?? "",
      attendant: state.staff.find((s) => s.role === "Attendant")?.id ?? "",
      date: state.remote
        ? schoolTime(
            state.remote.serverTime,
            state.remote.workspace.school.timezone,
          ).date
        : DEMO_DATE,
      departure: "15:30",
      arrival: "16:15",
      status: "Scheduled",
      operational: "On Schedule",
      driverConfirmed: false,
      attendantConfirmed: false,
      driverEnded: false,
      attendantEnded: false,
      connected: true,
      recurring: "Manual",
      history: [],
    },
    notice: {
      id: "",
      title: "",
      message: "",
      audience: "All approved parents",
      status: "Draft",
      time: "",
      history: [],
    },
    incident: {
      id: "",
      category: "Traffic congestion",
      bus: state.buses[0]?.id ?? "",
      trip:
        state.trips.find((t) => !["Completed", "Cancelled"].includes(t.status))
          ?.id ?? "",
      reporter: "Dr. Meera Nair",
      description: "",
      status: "Open",
      time: "",
      resolution: "",
      owner: "Dr. Meera Nair",
      history: [],
    },
    record: {
      id: "",
      type: "Service",
      bus: state.buses[0]?.id ?? "",
      date: state.remote
        ? schoolTime(
            state.remote.serverTime,
            state.remote.workspace.school.timezone,
          ).date
        : DEMO_DATE,
      detail: "",
      odometer: 0,
      quantity: "",
      cost: "",
      status: "Scheduled",
    },
    school: {
      id: "",
      name: "",
      city: "",
      contact: "",
      email: "",
      status: "Invited",
      onboarded: false,
      primary: "",
    },
    admin: {
      id: "",
      name: "",
      email: "",
      primary: false,
      active: false,
      invited: true,
    },
  };
  const [data, setData] = useState<any>(
    structuredClone(current ?? defaults[kind]),
  );
  const [error, setError] = useState("");
  const [stage, setStage] = useState(
    kind === "bus" ? Math.min((current as Bus)?.stage ?? 1, 5) : 1,
  );
  const set = (k: string, v: unknown) =>
    setData((x: any) => ({ ...x, [k]: v }));
  const input = (k: string, type = "text", required = true, extra = {}) => (
    <input
      name={k}
      type={type}
      value={data[k] ?? ""}
      onChange={(e) =>
        set(k, type === "number" ? Number(e.target.value) : e.target.value)
      }
      required={required}
      {...extra}
    />
  );
  const staffSelect = (key: string, role: string) => (
    <select
      value={data[key]}
      onChange={(e) => set(key, e.target.value)}
      required
    >
      <option value="">Select {role.toLowerCase()}</option>
      {state.staff
        .filter((x) => x.role === role)
        .map((x) => (
          <option key={x.id} value={x.id} disabled={!staffEligible(x)}>
            {x.name}
            {!staffEligible(x) ? " · ineligible" : ""}
          </option>
        ))}
    </select>
  );
  const save = async (e?: FormEvent, draft = false) => {
    e?.preventDefault();
    setError("");
    let result = structuredClone(data);
    if (kind === "trip") {
      result.history = [
        ...(result.history ?? []),
        `Demo · ${id ? "Schedule updated" : "Trip created"} by Dr. Meera Nair. Historical trips retained.`,
      ];
    }
    if (
      kind === "staff" &&
      state.staff.some(
        (s) =>
          s.id !== id &&
          (s.email.toLowerCase() === data.email.toLowerCase() ||
            s.phone === data.phone),
      )
    ) {
      setError("This email or phone is already registered to a staff account.");
      return;
    }
    if (
      kind === "student" &&
      state.students.some((s) => s.id !== id && s.id === data.id)
    ) {
      setError("Admission number already exists.");
      return;
    }
    if (kind === "bus") {
      result.stage = stage;
      if (!draft) {
        if (
          !result.photo ||
          !result.driver ||
          !result.attendant ||
          !result.reg ||
          !result.chassis ||
          !result.engine
        ) {
          setError(
            "Complete vehicle details, photograph and both staff assignments before submitting.",
          );
          return;
        }
        const problems = vehicleIssues(result, state.config.mandatoryDocs);
        if (problems.length) {
          setError(
            "Complete every mandatory document with its number, dates and file. Uploaded records remain subject to review.",
          );
          if (
            result.docs.some(
              (d: any) =>
                state.config.mandatoryDocs.includes(d.type) &&
                (!d.file ||
                  !d.expiry ||
                  (!state.remote && !d.issue) ||
                  !d.number),
            )
          )
            return;
        }
        result.status = "Under Review";
        result.stage = 5;
      } else result.status = "Draft";
    }
    if (
      kind === "student" &&
      !state.routes
        .find((r) => r.id === data.route)
        ?.stops.some((s) => s.name === data.stop)
    ) {
      setError("Select a stop on the assigned route.");
      return;
    }
    if (
      kind === "route" &&
      data.stops.some(
        (s: any) => !s.name.trim() || !s.time || !s.location.trim(),
      )
    ) {
      setError("Each stop needs a name, planned time and location.");
      return;
    }
    if (
      kind === "record" &&
      data.type === "Fuel" &&
      (!data.quantity ||
        Number(data.quantity) <= 0 ||
        !data.cost ||
        Number(data.cost) < 0)
    ) {
      setError(
        "Fuel records require a positive quantity and valid total cost.",
      );
      return;
    }
    const prefix: Record<EditorKind, string> = {
      student: "ADM",
      staff: "STF-",
      bus: "BUS-",
      route: "R",
      trip: "TRP-",
      notice: "ANN-",
      incident: "INC-",
      record: "REC-",
      school: "SCH-",
      admin: "ADM-",
    };
    if (!id && !result.id)
      result.id = prefix[kind] + (100 + state[collection].length + 1);
    if (kind === "school") {
      result.id =
        id ?? `SCH-${String(state.schools.length + 1).padStart(4, "0")}`;
      result.primary = result.contact;
    }
    const now = new Date().toLocaleString("en-IN", {
      dateStyle: "medium",
      timeStyle: "short",
    });
    if (kind === "notice") {
      result.time = now;
      result.history = [
        ...(result.history ?? []),
        `${now} · ${id ? "Updated" : "Draft created"} by Dr. Meera Nair`,
      ];
    }
    if (kind === "incident") {
      result.time = now;
      result.history = [
        ...(result.history ?? []),
        `${now} · ${id ? "Updated" : "Recorded"} by Dr. Meera Nair`,
      ];
    }
    let occurrences: Trip[] = [];
    if (kind === "trip") {
      try {
        occurrences = generateTripOccurrences(result, {
          ...state,
          trips: state.trips.filter((t) => t.id !== id),
        });
      } catch (error) {
        setError((error as Error).message);
        return;
      }
    }
    const saved = await change(
      (d) => {
        if (kind === "route") {
          d.trips.forEach((t) => {
            if (t.route === id && t.status === "Completed" && !t.routeSnapshot)
              t.routeSnapshot = structuredClone(
                d.routes.find((r) => r.id === id),
              );
          });
        }
        const rows = d[collection] as any[];
        const i = rows.findIndex((x) => x.id === id);
        if (kind === "trip") {
          if (i >= 0) rows.splice(i, 1);
          rows.push(...occurrences);
        } else if (i >= 0) rows[i] = result;
        else rows.push(result);
      },
      `${id ? "Updated" : "Created"} ${kind}${draft ? " draft" : ""}`,
      result.id,
      kind === "school"
        ? "Invitation generated locally · valid for 48 hours"
        : kind === "student"
          ? "Parent relationship requires school approval"
          : undefined,
    );
    if (saved !== false) onClose();
  };
  const busDoc = (index: number, key: string, value: string) => {
    const docs = [...data.docs];
    docs[index] = { ...docs[index], [key]: value };
    if (["file", "expiry", "number", "issue"].includes(key))
      docs[index].status = "Uploaded";
    set("docs", docs);
  };
  return (
    <form onSubmit={(e) => save(e)} className="editor-form">
      {error && (
        <div className="callout danger" role="alert">
          <AlertTriangle size={18} />
          {error}
        </div>
      )}
      {kind === "student" && (
        <>
          <div className="callout">
            Parent access starts only after invitation acceptance and school
            approval.{" "}
            {state.remote
              ? "This form saves an invitation and student record to your school."
              : "This form creates a local demonstration record."}
          </div>
          <div className="form-grid">
            <Field label="Admission number">
              {state.remote ? input("admission","text",true,{placeholder:"ADM1004"}) : input("id", "text", true, {readOnly:!!id,placeholder:"ADM1004"})}
            </Field>
            <Field label="Student name">{input("name")}</Field>
            <Field label="Class / division">{input("className")}</Field>
            <Field label="Guardian name">{input("parent","text",true,{readOnly:!!state.remote&&!!id&&data.email===(current as any)?.email})}</Field>
            <Field label="Guardian email">{input("email", "email")}</Field>
            <Field label="Guardian phone">
              {input("phone", "tel", true, { pattern: "[+0-9 ()-]{10,16}", readOnly:!!state.remote&&!!id&&((String(kind)==="staff")||(String(kind)==="student"&&data.email===(current as any)?.email)) })}
            </Field>
            <Field label="Assigned route">
              <select
                value={data.route}
                onChange={(e) => {
                  set("route", e.target.value);
                  set(
                    "stop",
                    state.routes.find((r) => r.id === e.target.value)?.stops[0]
                      ?.name ?? "",
                  );
                }}
              >
                {state.routes.map((r) => (
                  <option key={r.id} value={r.id}>
                    {r.id} · {r.name}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Pickup / drop stop">
              <select
                value={data.stop}
                onChange={(e) => set("stop", e.target.value)}
              >
                {state.routes
                  .find((r) => r.id === data.route)
                  ?.stops.map((s) => (
                    <option key={s.name}>{s.name}</option>
                  ))}
              </select>
            </Field>
          </div>
        </>
      )}
      {kind === "staff" && (
        <>
          <div className="form-grid">
            <Field label="Full name">{input("name","text",true,{readOnly:!!state.remote&&!!id})}</Field>
            <Field label="Role">
              <select
                value={data.role} disabled={!!state.remote&&!!id}
                onChange={(e) => set("role", e.target.value)}
              >
                {["Driver", "Attendant", "Fleet Manager"].map((x) => (
                  <option key={x}>{x}</option>
                ))}
              </select>
            </Field>
            <Field label="Email address">{input("email", "email",true,{readOnly:!!state.remote&&!!id})}</Field>
            <Field label="Phone number">
              {input("phone", "tel", true, { pattern: "[+0-9 ()-]{10,16}", readOnly:!!state.remote&&!!id&&((String(kind)==="staff")||(String(kind)==="student"&&data.email===(current as any)?.email)) })}
            </Field>
            <Field
              label={
                data.role === "Driver"
                  ? "Driving licence number"
                  : "Identity / employment reference"
              }
            >
              {input("licence", "text", false)}
            </Field>
            <Field
              label={
                data.role === "Driver"
                  ? "Licence expiry"
                  : "Document expiry (if applicable)"
              }
            >
              {input("expiry", "date", data.role === "Driver"&&(!state.remote||!!data.document))}
            </Field>
          </div>
          <Field
            label={
              state.remote
                ? "Identity document reference"
                : "Verification document (local filename only)"
            }
          >
            {state.remote ? <input value={data.document} onChange={e=>{set("document",e.target.value);set("status","Submitted");}} placeholder="Identity or submitted document reference"/> : <input type="file" accept=".pdf,image/*" onChange={e=>{set("document",e.target.files?.[0]?.name??"");set("status","Submitted");}}/>}
            {data.document && <small>{data.document}</small>}
          </Field>
          <div className="callout">
            {state.remote ? "The invited staff member verifies their own contact. Identity references and licence renewals are submissions for an independent school review." : "Invitation and document upload are simulated. Uploading a file does not verify eligibility."}
          </div>
        </>
      )}
      {kind === "bus" && (
        <>
          <Steps
            current={stage}
            labels={["Vehicle", "Documents", "Photographs", "Staff", "Review"]}
          />
          {stage === 1 && (
            <div className="form-grid">
              <Field label="Registration number">{input("reg")}</Field>
              {state.remote&&<Field label="Manufacturer">{input("manufacturer")}</Field>}<Field label={state.remote?"Model":"Manufacturer / model"}>{input("model")}</Field>
              <Field label="Manufacturing year">
                {input("year", "number", true, { min: 1990, max: 2027 })}
              </Field>
              <Field label="Seating capacity">
                {input("capacity", "number", true, { min: 1, max: 100 })}
              </Field>
              <Field label="Chassis number">{input("chassis")}</Field>
              <Field label="Engine number">{input("engine")}</Field>
              <Field label="Ownership">
                <select
                  value={data.owner}
                  onChange={(e) => set("owner", e.target.value)}
                >
                  <option>School owned</option>
                  <option>Leased</option>
                  <option>Contracted operator</option>
                </select>
              </Field>
            </div>
          )}
          {stage === 2 && (
            <>
              <p className="muted">
                Checklist follows this school's demonstration configuration.
                Every uploaded document requires a separate review.
              </p>
              {data.docs.map((doc: any, i: number) => (
                <div className="doc-editor" key={doc.type}>
                  <div className="section-row">
                    <strong>{doc.type}</strong>
                    <span>
                      {state.config.mandatoryDocs.includes(doc.type)
                        ? "Required"
                        : "Optional"}{" "}
                      · {doc.status}
                    </span>
                  </div>
                  <div className="form-grid">
                    <Field label="Document number">
                      <input
                        value={doc.number}
                        onChange={(e) => busDoc(i, "number", e.target.value)}
                        required={
                          state.config.mandatoryDocs.includes(doc.type) ||
                          !!doc.file
                        }
                      />
                    </Field>
                    <Field label="Issue date">
                      <input
                        type="date"
                        value={doc.issue}
                        onChange={(e) => busDoc(i, "issue", e.target.value)}
                        required={
                          !state.remote &&
                          (state.config.mandatoryDocs.includes(doc.type) ||
                            !!doc.file)
                        }
                      />
                    </Field>
                    <Field label="Expiry date">
                      <input
                        type="date"
                        min={doc.issue}
                        value={doc.expiry}
                        onChange={(e) => busDoc(i, "expiry", e.target.value)}
                        required={
                          state.config.mandatoryDocs.includes(doc.type) ||
                          !!doc.file
                        }
                      />
                    </Field>
                    <Field label="Select document">
                      <input
                        type="file"
                        accept=".pdf,image/*"
                        onChange={(e) =>
                          busDoc(
                            i,
                            "file",
                            e.target.files?.[0]
                              ? state.remote
                                ? rememberFile(e.target.files[0])
                                : e.target.files[0].name
                              : "",
                          )
                        }
                      />
                      <small>
                        {pendingFiles.get(doc.file)?.name ||
                          doc.file ||
                          (state.remote
                            ? "Choose a PDF, PNG or JPEG for upload"
                            : "Filename stored locally only")}
                      </small>
                    </Field>
                  </div>
                </div>
              ))}
            </>
          )}
          {stage === 3 && (
            <>
              <Field label="Vehicle photograph">
                <input
                  type="file"
                  accept="image/*"
                  onChange={(e) => {
                    const file = e.target.files?.[0];
                    if (!file) return;
                    if (!state.remote) {
                      set("photo", file.name);
                      return;
                    }
                    if (
                      !["image/png", "image/jpeg"].includes(file.type) ||
                      file.size > 1500000
                    ) {
                      setError(
                        "Choose a PNG or JPEG photo smaller than 1.5 MB.",
                      );
                      return;
                    }
                    const reader = new FileReader();
                    reader.onload = () => set("photo", String(reader.result));
                    reader.readAsDataURL(file);
                  }}
                />
              </Field>
              {data.photo ? (
                <div className="upload-preview">
                  <Check size={24} />
                  {data.photo.startsWith("data:image/") ? (
                    <img
                      src={data.photo}
                      alt="Selected vehicle"
                      style={{ maxHeight: 150, maxWidth: "100%" }}
                    />
                  ) : (
                    <strong>{data.photo}</strong>
                  )}
                  <span>
                    {state.remote
                      ? "Photo presence will be recorded. The selected image file is not uploaded."
                      : "Filename saved locally; no upload service connected."}
                  </span>
                </div>
              ) : (
                <div className="upload-preview">
                  <Upload size={34} />
                  <strong>Add a photograph for identification</strong>
                  <span>JPG or PNG · demonstration only</span>
                </div>
              )}
            </>
          )}
          {stage === 4 && (
            <>
              <div className="form-grid">
                <Field label="Eligible driver">
                  {staffSelect("driver", "Driver")}
                </Field>
                <Field label="Eligible attendant">
                  {staffSelect("attendant", "Attendant")}
                </Field>
              </div>
              <div className="callout">
                Vehicle associations can be shared. Each trip will independently
                check staff availability and assignment conflicts.
              </div>
            </>
          )}
          {stage === 5 && (
            <>
              <div className="summary-grid">
                <div>
                  <small>Vehicle</small>
                  <strong>{data.reg || "Not supplied"}</strong>
                  <span>
                    {data.model} · {data.capacity} seats
                  </span>
                </div>
                <div>
                  <small>Document records</small>
                  <strong>
                    {data.docs.filter((x: any) => x.file).length} /{" "}
                    {data.docs.length} supplied
                  </strong>
                  <span>School verification required</span>
                </div>
                <div>
                  <small>Assigned team</small>
                  <strong>
                    {state.staff.find((x) => x.id === data.driver)?.name ||
                      "Driver required"}
                  </strong>
                  <span>
                    {state.staff.find((x) => x.id === data.attendant)?.name ||
                      "Attendant required"}
                  </span>
                </div>
              </div>
              <div className="callout">
                Submit for review. Final operational approval remains blocked
                until all required records are valid and verified.
              </div>
            </>
          )}
          <div className="form-footer">
            <button
              type="button"
              className="button secondary"
              onClick={() => save(undefined, true)}
            >
              Save draft & close
            </button>
            <div>
              {stage > 1 && (
                <button
                  type="button"
                  className="button secondary"
                  onClick={() => setStage(stage - 1)}
                >
                  <ArrowLeft size={16} />
                  Back
                </button>
              )}
              {stage < 5 ? (
                <button
                  type="button"
                  className="button primary"
                  onClick={(e) => {
                    const f = e.currentTarget.closest("form");
                    if (f?.reportValidity()) setStage(stage + 1);
                  }}
                >
                  Continue
                  <ArrowRight size={16} />
                </button>
              ) : (
                <button className="button primary" type="submit">
                  Submit for review
                </button>
              )}
            </div>
          </div>
        </>
      )}
      {kind === "route" && (
        <>
          <div className="form-grid">
            <Field label="Route name">{input("name")}</Field>
            <Field label="Session / direction">
              <select
                value={data.session}
                onChange={(e) => set("session", e.target.value)}
              >
                {[
                  "Morning",
                  "Afternoon",
                  "Both directions",
                  "Special event",
                ].map((x) => (
                  <option key={x}>{x}</option>
                ))}
              </select>
            </Field>
          </div>
          <div className="section-row">
            <h3>Ordered stops</h3>
            <button
              className="button secondary small"
              type="button"
              onClick={() =>
                set("stops", [
                  ...data.stops,
                  { name: "", time: "08:00", location: "" },
                ])
              }
            >
              <Plus size={15} />
              Add stop
            </button>
          </div>
          {data.stops.map((s: any, i: number) => (
            <div className="stop-editor" key={i}>
              <span className="stop-number">{i + 1}</span>
              <Field label="Stop name">
                <input
                  required
                  value={s.name}
                  onChange={(e) =>
                    set(
                      "stops",
                      data.stops.map((x: any, j: number) =>
                        i === j ? { ...x, name: e.target.value } : x,
                      ),
                    )
                  }
                />
              </Field>
              <Field label="Planned time">
                <input
                  required
                  type="time"
                  value={s.time}
                  onChange={(e) =>
                    set(
                      "stops",
                      data.stops.map((x: any, j: number) =>
                        i === j ? { ...x, time: e.target.value } : x,
                      ),
                    )
                  }
                />
              </Field>
              <Field label="Map coordinates">
                <input
                  required
                  placeholder="Latitude, longitude"
                  value={s.location}
                  onChange={(e) =>
                    set(
                      "stops",
                      data.stops.map((x: any, j: number) =>
                        i === j ? { ...x, location: e.target.value } : x,
                      ),
                    )
                  }
                />
              </Field>
              <button
                type="button"
                className="icon-button"
                aria-label={`Move stop ${i + 1} up`}
                disabled={i === 0}
                onClick={() => {
                  const a = [...data.stops];
                  [a[i], a[i - 1]] = [a[i - 1], a[i]];
                  set("stops", a);
                }}
              >
                ↑
              </button>
              <button
                type="button"
                className="icon-button"
                aria-label={`Remove stop ${i + 1}`}
                disabled={data.stops.length === 1}
                onClick={() =>
                  set(
                    "stops",
                    data.stops.filter((_: any, j: number) => i !== j),
                  )
                }
              >
                <Trash2 size={16} />
              </button>
            </div>
          ))}
          {state.remote && (
            <Suspense fallback={<p role="status">Loading stop map…</p>}>
              <RouteMapEditor
                route={{ ...data, id: data.id || "new-route" }}
                onChange={(stops) => set("stops", stops)}
              />
            </Suspense>
          )}
          <div className="callout">
            Editing this route preserves completed trip history. Affected
            approved parents receive a route change notification in their school
            account.
          </div>
        </>
      )}
      {kind === "trip" && (
        <>
          <div className="form-grid">
            <Field label="Route">
              <select
                value={data.route}
                onChange={(e) => set("route", e.target.value)}
              >
                {state.routes.map((x) => (
                  <option key={x.id} value={x.id}>
                    {x.id} · {x.name}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Vehicle">
              <select
                value={data.bus}
                onChange={(e) => set("bus", e.target.value)}
              >
                {state.buses.map((x) => (
                  <option key={x.id} value={x.id}>
                    {x.id} · {x.reg} · {x.status}
                  </option>
                ))}
              </select>
            </Field>
            <Field label="Driver">{staffSelect("driver", "Driver")}</Field>
            <Field label="Attendant">
              {staffSelect("attendant", "Attendant")}
            </Field>
            <Field label="Departure date">{input("date", "date")}</Field>
            <Field label="Schedule type">
              <select
                value={data.recurring}
                onChange={(e) => set("recurring", e.target.value)}
              >
                <option>Manual</option>
                <option>Selected weekdays</option>
              </select>
            </Field>
            <Field label="Departure">{input("departure", "time")}</Field>
            <Field label="Expected arrival">{input("arrival", "time")}</Field>
          </div>
          {data.recurring === "Selected weekdays" && (
            <>
              <Field label="Repeat until (up to 60 generated demo trips)">
                <input
                  type="date"
                  min={data.date}
                  required
                  value={data.endDate ?? data.date}
                  onChange={(e) => set("endDate", e.target.value)}
                />
              </Field>
              <div className="weekday-picker">
                {["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].map(
                  (d, i) => (
                    <label key={d}>
                      <input
                        type="checkbox"
                        checked={(data.weekdays ?? []).includes(i)}
                        onChange={(e) =>
                          set(
                            "weekdays",
                            e.target.checked
                              ? [...(data.weekdays ?? []), i]
                              : (data.weekdays ?? []).filter(
                                  (x: number) => x !== i,
                                ),
                          )
                        }
                      />
                      {d}
                    </label>
                  ),
                )}
              </div>
            </>
          )}
          {tripIssues(data, state).length > 0 && (
            <div className="callout danger">
              <AlertTriangle size={18} />
              <div>
                <strong>Assignment requires attention</strong>
                {tripIssues(data, state).map((x) => (
                  <p key={x}>{x}</p>
                ))}
              </div>
            </div>
          )}
          <div className="callout">
            Schedules create independent trip records. Staff confirm their own
            presence and completion{" "}
            {state.remote
              ? "using their own Android accounts."
              : "in the trip simulation."}
          </div>
        </>
      )}
      {kind === "notice" && (
        <>
          <Field label="Announcement title">{input("title")}</Field>
          <Field label="Message">
            <textarea
              required
              rows={5}
              value={data.message}
              onChange={(e) => set("message", e.target.value)}
            />
          </Field>
          <Field label="Parent audience">
            <select
              value={data.audience}
              onChange={(e) => set("audience", e.target.value)}
            >
              <option>All approved parents</option>
              {state.routes.map((x) => (
                <option key={x.id} value={x.id}>
                  {x.id} · Approved parents on {x.name}
                </option>
              ))}
            </select>
          </Field>
          <div className="callout">
            {state.remote ? "Save a draft, then publish from its detail view to notify the approved parent audience in their school account." : "Saved as a draft. Publish from its detail view to record a simulated notification for relevant approved parents."}
          </div>
        </>
      )}
      {kind === "incident" && (
        <>
          <div className="form-grid">
            <Field label="Category">
              <select
                value={data.category}
                onChange={(e) => set("category", e.target.value)}
              >
                {[
                  "Traffic congestion",
                  "Breakdown",
                  "Road closure",
                  "Route diversion",
                  "Mechanical warning",
                  "Unexpected stoppage",
                  "Other disruption",
                ].map((x) => (
                  <option key={x}>{x}</option>
                ))}
              </select>
            </Field>
            <Field label="Vehicle">
              <select
                value={data.bus}
                onChange={(e) => set("bus", e.target.value)}
              >
                {state.buses.map((x) => (
                  <option key={x.id}>{x.id}</option>
                ))}
              </select>
            </Field>
            <Field label="Associated trip">
              <select
                value={data.trip}
                onChange={(e) => set("trip", e.target.value)}
              >
                <option>—</option>
                {state.trips.map((x) => (
                  <option key={x.id}>{x.id}</option>
                ))}
              </select>
            </Field>
            <Field label="Responsible person">{input("owner")}</Field>
          </div>
          <Field label="Description / estimated additional delay">
            <textarea
              required
              rows={4}
              value={data.description}
              onChange={(e) => set("description", e.target.value)}
              placeholder="Record the situation and any estimated delay. Estimates are not guaranteed arrival times."
            />
          </Field>
          <div className="callout">
            {state.remote
              ? "Your authenticated identity and timestamp are recorded. Approved parents receive the associated trip update in their account."
              : "Reporter and timestamp are recorded. Parent updates remain a local simulation."}
          </div>
        </>
      )}
      {kind === "record" && (
        <>
          <div className="form-grid">
            <Field label="Record type">
              <select
                value={data.type}
                onChange={(e) => {
                  set("type", e.target.value);
                  set(
                    "status",
                    e.target.value === "Inspection"
                      ? "Passed"
                      : e.target.value === "Service"
                        ? "Scheduled"
                        : "Recorded",
                  );
                }}
              >
                {["Service", "Repair", "Fuel", "Odometer", "Inspection"].map(
                  (x) => (
                    <option key={x}>{x}</option>
                  ),
                )}
              </select>
            </Field>
            <Field label="Vehicle">
              <select
                value={data.bus}
                onChange={(e) => set("bus", e.target.value)}
              >
                {state.buses.map((x) => (
                  <option key={x.id}>{x.id}</option>
                ))}
              </select>
            </Field>
            <Field label="Date">{input("date", "date")}</Field>
            <Field label="Odometer reading (km)">
              {input("odometer", "number", true, { min: 0 })}
            </Field>
            {data.type === "Fuel" && (
              <>
                <Field label="Quantity (litres)">
                  {input("quantity", "number", true, { min: 0.1, step: 0.1 })}
                </Field>
                <Field label="Total cost (₹)">
                  {input("cost", "number", true, { min: 0, step: 0.01 })}
                </Field>
              </>
            )}
            {data.type === "Inspection" && (
              <Field label="Inspection result">
                <select
                  value={data.status}
                  onChange={(e) => set("status", e.target.value)}
                >
                  <option>Passed</option>
                  <option>Defects found</option>
                  <option>Corrective action completed</option>
                </select>
              </Field>
            )}
          </div>
          <Field label="Work, inspection checklist or corrective action details">
            <textarea
              required
              rows={4}
              value={data.detail}
              onChange={(e) => set("detail", e.target.value)}
            />
          </Field>
        </>
      )}
      {kind === "school" && (
        <>
          <div className="callout">
            School onboarding is invitation only. A unique School ID and a local
            invitation preview will be generated.
          </div>
          <div className="form-grid">
            <Field label="School name">{input("name")}</Field>
            <Field label="City / region">{input("city")}</Field>
            <Field label="Initial administrator name">{input("contact")}</Field>
            <Field label="Administrator email">{input("email", "email")}</Field>
          </div>
        </>
      )}
      {kind === "admin" && (
        <>
          <div className="callout">
            Additional administrators use an invitation. At least one active
            school administrator is always retained.
          </div>
          <div className="form-grid">
            <Field label="Administrator name">{input("name")}</Field>
            <Field label="Email address">{input("email", "email")}</Field>
          </div>
        </>
      )}
      {kind !== "bus" && (
        <div className="form-footer">
          <button type="button" className="button secondary" onClick={onClose}>
            Cancel
          </button>
          <button type="submit" className="button primary">
            <Check size={16} />
            {kind === "school" || kind === "staff" || kind === "admin"
              ? state.remote
                ? "Create invitation"
                : "Create local invitation"
              : kind === "notice"
                ? "Save announcement draft"
                : id
                  ? "Save changes"
                  : "Save " +
                    (
                      {
                        student: "student & invitation",
                        route: "route",
                        trip: "schedule",
                        incident: "incident",
                        record: "record",
                      } as any
                    )[kind]}
          </button>
        </div>
      )}
    </form>
  );
}
