import React from "react";
import ReactDOM from "react-dom/client";
import App from "./App";
import "./styles.css";
import { configureOfflineShell, OFFLINE_DEMO } from "./offline-demo";

if (OFFLINE_DEMO) {
  document.title = "Sarathy Offline Demo";
  const manifest = document.createElement("link");
  manifest.rel = "manifest";
  manifest.href = new URL("offline-demo.webmanifest", document.baseURI).href;
  document.head.append(manifest);
}
ReactDOM.createRoot(document.getElementById("root")!).render(
  <React.StrictMode>
    <App />
  </React.StrictMode>,
);
void configureOfflineShell().catch(() => {});
