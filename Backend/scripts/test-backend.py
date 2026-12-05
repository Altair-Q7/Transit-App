"""Run real Frappe/MariaDB QA in isolated UUID tenants, never reset demo data."""

import subprocess
from pathlib import Path

root = Path(__file__).resolve().parents[1]
compose = [
    "docker",
    "compose",
    "--env-file",
    str(root / ".env.frappe"),
    "-f",
    str(root / "deploy/compose.local.yml"),
]
container = subprocess.check_output(
    compose + ["ps", "-q", "backend"], text=True
).strip()
if not container:
    raise SystemExit(
        "Start the local backend first: python Backend/scripts/setup-local.py"
    )
artifacts = root / "artifacts"
artifacts.mkdir(exist_ok=True)
for suite in ["identity", "tracking", "workflows", "platform_desk"]:
    destination = "/tmp/sarathy-qa-" + suite + ".py"
    subprocess.run(
        [
            "docker",
            "cp",
            str(root / "tests" / (suite + ".py")),
            container + ":" + destination,
        ],
        check=True,
    )
    log = artifacts / ("test-" + suite + ".log")
    log.touch(mode=0o600, exist_ok=True)
    log.chmod(0o600)
    with log.open("w") as output:
        result = subprocess.run(
            [
                "docker",
                "exec",
                "-e",
                "SARATHY_DESK_HTTP_BASE=http://127.0.0.1:8000",
                "-w",
                "/home/frappe/frappe-bench/sites",
                container,
                "/home/frappe/frappe-bench/env/bin/python",
                destination,
            ],
            stdout=output,
            stderr=subprocess.STDOUT,
        )
    for line in log.read_text().splitlines():
        if line.startswith(("PASS ", " -")):
            print(line, flush=True)
    if result.returncode:
        raise SystemExit(suite + " failed; private diagnostics: " + str(log))
print("All backend QA suites passed; UUID test tenants cleaned up.")
