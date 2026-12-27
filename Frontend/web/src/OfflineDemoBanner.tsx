import { useEffect, useState } from "react";
import { Database, WifiOff } from "lucide-react";
import { OFFLINE_DEMO, OFFLINE_SHELL_EVENT, offlineShellReady } from "./offline-demo";

export default function OfflineDemoBanner({ saved, recovery }: { saved: boolean; recovery?: string | null }) {
  const [ready, setReady] = useState(offlineShellReady);
  useEffect(() => {
    const changed = (event: Event) =>
      setReady(!!(event as CustomEvent<boolean>).detail);
    window.addEventListener(OFFLINE_SHELL_EVENT, changed);
    return () => window.removeEventListener(OFFLINE_SHELL_EVENT, changed);
  }, []);
  return (
    <div className={`offline-demo-banner ${saved ? "" : "storage-warning"}`}>
      {saved ? <Database size={18} /> : <WifiOff size={18} />}
      <div>
        <strong>{OFFLINE_DEMO ? "Offline demo" : "Local demo"}</strong>
        <span>
          {saved
            ? " One fictional school, shared by both administrator roles in this browser. Changes survive sign-out and reload."
            : " Browser storage is unavailable or full. Changes can be used in this session but cannot be saved."}
        </span>
        {OFFLINE_DEMO && (
          <small role="status" data-offline-ready={ready}>
            {ready
              ? "Ready to reopen without internet. Maps and movement are illustrative."
              : "Preparing offline files. Keep this page open until ready; localhost or HTTPS is required."}
          </small>
        )}
        {recovery && <small>
          An unreadable previous save was preserved before restoring the fictional school.{" "}
          <button className="text-link" onClick={() => {
            const previous = localStorage.getItem(recovery);
            if (previous === null) return;
            const url = URL.createObjectURL(new Blob([previous], { type: "application/json" }));
            const link = document.createElement("a");
            link.href = url;
            link.download = "sarathy-demo-recovery.json";
            link.click();
            URL.revokeObjectURL(url);
          }}>Download previous save</button>
        </small>}
      </div>
    </div>
  );
}
