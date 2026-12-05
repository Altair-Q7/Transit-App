"""Container-only initialisation. Existing sites, passwords and demo data survive."""

import json
import os
import subprocess
from pathlib import Path

ROOT = Path("/home/frappe/frappe-bench")
os.chdir(ROOT)
LOG = Path("/tmp/sarathy-setup-private.log")
LOG.touch(mode=0o600, exist_ok=True)
LOG.chmod(0o600)


def run(args):
    # Bench tracebacks can contain database credentials in local variables.
    with LOG.open("a") as output:
        result = subprocess.run(args, stdout=output, stderr=subprocess.STDOUT)
    if result.returncode:
        raise SystemExit("Site setup failed. Private diagnostics: " + str(LOG))


common = ROOT / "sites/common_site_config.json"
config = json.loads(common.read_text()) if common.exists() else {}
config.update(
    {
        "db_host": "db",
        "db_port": 3306,
        "redis_cache": "redis://redis-cache:6379",
        "redis_queue": "redis://redis-queue:6379",
        "redis_socketio": "redis://redis-queue:6379",
        "socketio_port": 9000,
        "default_site": "sarathy.local",
        "serve_default_site": True,
    }
)
common.write_text(json.dumps(config, indent=2))
(ROOT / "sites/apps.txt").write_text("frappe\nerpnext\nsarathy\n")
site = ROOT / "sites/sarathy.local"
fresh = not (site / "site_config.json").exists()
if fresh:
    print("Creating isolated Frappe site and installing ERPNext...", flush=True)
    run(
        [
            "bench",
            "new-site",
            "sarathy.local",
            "--db-type",
            "mariadb",
            "--db-host",
            "db",
            "--db-root-password",
            os.environ["MARIADB_ROOT_PASSWORD"],
            "--admin-password",
            os.environ["SARATHY_ADMIN_PASSWORD"],
            "--mariadb-user-host-login-scope",
            "%",
            "--install-app",
            "erpnext",
        ]
    )
p = site / "site_config.json"
config = json.loads(p.read_text())
# Keep existing token secrets unless this is the first setup.
config.setdefault("sarathy_token_secret", os.environ["SARATHY_TOKEN_SECRET"])
config.setdefault("sarathy_demo_enabled", 1)
config.setdefault("sarathy_managed_site", 1)
config.setdefault("allow_cors", ["http://127.0.0.1:5173", "http://localhost:5173"])
config.setdefault("allowed_referrers", config["allow_cors"])
config.setdefault("host_name", "http://127.0.0.1:8001")
config.update({"developer_mode": 0, "allow_tests": False})
# Frappe's global time-cost limiter is in addition to account-specific limits.
config.setdefault("rate_limit", {"limit": 600, "window": 3600})
p.write_text(json.dumps(config, indent=2))
p.chmod(0o600)
print("Installing/migrating Sarathy; existing records are retained...", flush=True)
run(["bench", "--site", "sarathy.local", "install-app", "sarathy"])
run(["bench", "--site", "sarathy.local", "migrate"])
run(["bench", "--site", "sarathy.local", "execute", "sarathy.services.seed.seed_demo"])
print(
    "Sarathy site ready. Existing passwords and St. Carlos data retained.", flush=True
)
