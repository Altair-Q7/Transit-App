import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";
import { offlineDemoPlugin } from "./scripts/offline-demo-plugin";
import path from "node:path";

export default defineConfig(({ mode }) => {
  const demo = loadEnv(mode, process.cwd(), "VITE_").VITE_OFFLINE_DEMO === "true";
  return {
    base: demo ? "./" : "/",
    plugins: [react(), ...(demo ? [offlineDemoPlugin()] : [])],
    resolve: demo ? { alias: { "./ConnectedMap": path.resolve(process.cwd(), "src/OfflineConnectedMap.tsx") } } : {},
    build: { outDir: demo ? "dist-demo" : "dist" },
  };
});
