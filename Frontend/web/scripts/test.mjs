import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
// Recent Node versions expose a host file-backed Web Storage API. The DOM
// tests must use jsdom's browser storage, including inside Vitest workers.
const major = Number(process.versions.node.split(".")[0]);
const env = {
  ...process.env,
  VITE_API_BASE_URL: "",
  VITE_API_PROVIDER: "rest",
};
if (major >= 22)
  env.NODE_OPTIONS =
    `${env.NODE_OPTIONS || ""} --no-experimental-webstorage`.trim();
const runner = fileURLToPath(
  new URL("../node_modules/vitest/vitest.mjs", import.meta.url),
);
const result = spawnSync(
  process.execPath,
  [runner, "run", ...process.argv.slice(2)],
  { stdio: "inherit", env },
);
process.exit(result.status ?? 1);
