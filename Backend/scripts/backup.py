"""Create a private native Frappe SQL/files/config backup without stopping apps."""

import argparse
from pathlib import Path
from datetime import datetime, timezone
import subprocess

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("--production", action="store_true")
args = p.parse_args()
root = Path(__file__).resolve().parents[1]
config = "compose.production.yml" if args.production else "compose.local.yml"
compose = [
    "docker",
    "compose",
    "--env-file",
    str(root / ".env.frappe"),
    "-f",
    str(root / "deploy" / config),
]
container = subprocess.check_output(
    compose + ["ps", "-q", "backend"], text=True
).strip()
if not container:
    p.error("Start the selected backend first.")
folder = (
    root / "artifacts/backups" / datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
)
folder.mkdir(parents=True, mode=0o700)
log = folder / "backup-private.log"
with log.open("w") as output:
    result = subprocess.run(
        compose
        + [
            "exec",
            "-T",
            "backend",
            "bench",
            "--site",
            "sarathy.local",
            "backup",
            "--with-files",
        ],
        stdout=output,
        stderr=subprocess.STDOUT,
    )
log.chmod(0o600)
if result.returncode:
    raise SystemExit("Backup failed; private log: " + str(log))
subprocess.run(
    [
        "docker",
        "cp",
        container + ":/home/frappe/frappe-bench/sites/sarathy.local/private/backups/.",
        str(folder),
    ],
    check=True,
)
for file in folder.rglob("*"):
    if file.is_file():
        file.chmod(0o600)
print("Private database, files and site-config backups copied to " + str(folder))
