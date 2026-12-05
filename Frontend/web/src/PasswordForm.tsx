import { useState } from "react";
import type { ApiClient } from "./api/client";
import { Field } from "./components";
export default function PasswordForm({ api }: { api: ApiClient }) {
  const [oldPassword, setOld] = useState("");
  const [newPassword, setNew] = useState("");
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(false);
  return (
    <form
      className="password-form"
      onSubmit={async (e) => {
        e.preventDefault();
        setBusy(true);
        setMessage("");
        try {
          await api.password(oldPassword, newPassword);
          setOld("");
          setNew("");
          setError(false);
          setMessage(
            "Password changed. Your other sessions have been revoked.",
          );
        } catch (e) {
          setError(true);
          setMessage((e as Error).message);
        } finally {
          setBusy(false);
        }
      }}
    >
      <h3>Change password</h3>
      <Field label="Current password">
        <input
          type="password"
          required
          autoComplete="current-password"
          value={oldPassword}
          onChange={(e) => setOld(e.target.value)}
        />
      </Field>
      <Field label="New password">
        <input
          type="password"
          required
          minLength={8}
          autoComplete="new-password"
          value={newPassword}
          onChange={(e) => setNew(e.target.value)}
        />
      </Field>
      <p className="muted small-text">
        Use at least eight characters, a number and a special character.
      </p>
      {message && (
        <p
          className={error ? "form-error" : "callout success"}
          role={error ? "alert" : "status"}
        >
          {message}
        </p>
      )}
      <button className="button secondary" disabled={busy}>
        Update password
      </button>
    </form>
  );
}
