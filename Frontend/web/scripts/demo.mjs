import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const command = process.argv[2];
if (!["build", "preview"].includes(command)) throw new Error("Use build or preview.");
const env = { ...process.env, VITE_OFFLINE_DEMO: "true" };
function run(file, args) {
  const result = spawnSync(process.execPath,
    [fileURLToPath(new URL(file, import.meta.url)), ...args],
    { env, stdio: "inherit" });
  if (result.status !== 0) process.exit(result.status ?? 1);
}
if (command === "build") run("../node_modules/typescript/bin/tsc", ["-b"]);
run("../node_modules/vite/bin/vite.js", [command, "--mode", "demo",
  ...(command === "preview" ? ["--host", "127.0.0.1", "--port", "4174"] : []),
  ...process.argv.slice(3)]);
