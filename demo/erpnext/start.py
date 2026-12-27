#!/usr/bin/env python3
"""Open the real Sarathy ERPNext Desk, safely resuming its persistent local stack.

The default reuses a healthy server without running Docker or setup. For a
stopped, previously installed site it starts existing containers without
recreating them. --setup explicitly allows the normal first-install/migration
procedure. This script never resets, restores or removes school data.
"""

import argparse
import json
from pathlib import Path
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import webbrowser


ROOT = Path(__file__).resolve().parents[2]
BACKEND = ROOT / "Backend"
# Keep native diagnostics outside the demo folder that the desktop launcher
# serves over HTTP. Bench failures can contain database credentials.
STATE = BACKEND / "artifacts/demo-launcher"
BASE_URL = "http://127.0.0.1:8001"
PAGE = "/desk/sarathy-platform"
SITE_CONFIG = "/home/frappe/frappe-bench/sites/sarathy.local/site_config.json"
SERVICES = ["db", "redis-cache", "redis-queue", "backend", "websocket", "worker", "scheduler", "gateway"]


def healthy(base_url=BASE_URL):
    request = urllib.request.Request(
        base_url.rstrip("/") + "/api/method/sarathy.api.dispatch",
        data=json.dumps({"path": "/healthz", "method": "GET", "body": {}}).encode(),
        headers={"Content-Type": "application/json", "Accept": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=3) as response:
            result = json.load(response).get("message", {})
        return (
            result.get("status") == "ok"
            and result.get("service") == "Sarathy"
            and result.get("backend") == "Frappe + ERPNext"
        )
    except (OSError, ValueError, AttributeError, urllib.error.URLError):
        return False


def private_run(command, *, capture=False):
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    STATE.chmod(0o700)
    log = STATE / "launcher-private.log"
    log.touch(mode=0o600, exist_ok=True)
    log.chmod(0o600)
    with log.open("a") as output:
        result = subprocess.run(
            command,
            cwd=ROOT,
            text=True,
            stdout=subprocess.PIPE if capture else output,
            stderr=output,
        )
        if capture:
            output.write(result.stdout)
    if result.returncode:
        raise RuntimeError("Command failed. Private diagnostics: " + str(log))
    return result.stdout if capture else ""


def resume_existing():
    require_repository()
    env = BACKEND / ".env.frappe"
    if not env.is_file():
        raise RuntimeError(
            "This checkout has not been set up. Run this launcher with --setup once."
        )
    compose = [
        "docker", "compose", "--project-name", "sarathy", "--env-file", str(env),
        "-f", str(BACKEND / "deploy/compose.local.yml"),
    ]
    backend_ids = private_run(compose + ["ps", "-a", "-q", "backend"], capture=True).strip().splitlines()
    db_ids = private_run(compose + ["ps", "-a", "-q", "db"], capture=True).strip().splitlines()
    if len(backend_ids) != 1 or len(db_ids) != 1:
        raise RuntimeError(
            "The existing Sarathy containers were not found. Run with --setup for first installation."
        )
    backend = json.loads(private_run(["docker", "inspect", backend_ids[0]], capture=True))[0]
    if backend["Config"]["Labels"].get("com.docker.compose.project") != "sarathy":
        raise RuntimeError("The existing backend is not the Sarathy project.")
    sites = [
        mount for mount in backend["Mounts"]
        if mount["Destination"] == "/home/frappe/frappe-bench/sites" and mount["Type"] == "volume"
    ]
    if len(sites) != 1:
        raise RuntimeError("A persistent Sarathy sites volume was not found; setup needs review.")
    check_site = (
        "import json;from pathlib import Path;"
        "p=Path(" + repr(SITE_CONFIG) + ");"
        "c=json.loads(p.read_text());"
        "assert c.get('db_name') and c.get('db_password') and c.get('sarathy_managed_site');"
        "assert 'sarathy' in Path('/home/frappe/frappe-bench/sites/apps.txt').read_text().splitlines()"
    )
    if backend["State"]["Running"]:
        private_run(["docker", "exec", backend_ids[0], "python", "-c", check_site])
    else:
        # Inspect the saved configuration through a read-only volume mount.
        # No database connection, network, migration or seed is involved.
        private_run([
            "docker", "run", "--rm", "--network", "none", "--read-only",
            "--entrypoint", "/home/frappe/frappe-bench/env/bin/python",
            "--mount", "type=volume,source=" + sites[0]["Name"]
            + ",target=/home/frappe/frappe-bench/sites,readonly",
            backend["Image"], "-c", check_site,
        ])
    print("Resuming the existing persistent Sarathy services…", flush=True)
    private_run(compose + ["up", "-d", "--no-recreate", *SERVICES])


def require_repository():
    if not (BACKEND / "scripts/setup-local.py").is_file():
        raise RuntimeError(
            "Starting real ERPNext requires the full Transit-App repository including Backend/. "
            "Run this launcher from that repository. The portable Android/browser demos remain standalone."
        )


def check_setup_location():
    """A second checkout must not provision over another checkout's stack."""
    ids = private_run(
        ["docker", "ps", "-a", "--filter", "label=com.docker.compose.project=sarathy",
         "--filter", "label=com.docker.compose.service=backend", "-q"],
        capture=True,
    ).strip().splitlines()
    if not ids:
        return
    if len(ids) != 1:
        raise RuntimeError("Several Sarathy backend containers were found; review the local installation first.")
    metadata = json.loads(private_run(["docker", "inspect", ids[0]], capture=True))[0]
    source = [
        Path(mount["Source"]).resolve()
        for mount in metadata["Mounts"]
        if mount["Destination"] == "/home/frappe/frappe-bench/apps/sarathy" and mount["Type"] == "bind"
    ]
    expected = (BACKEND / "frappe-bench-app/sarathy").resolve()
    if source != [expected]:
        raise RuntimeError(
            "An existing Sarathy stack belongs to another checkout. Resume it from its original "
            "repository folder instead of running setup here. Its data has been left intact."
        )


def ensure_backend(*, setup=False, base_url=BASE_URL):
    if healthy(base_url):
        return base_url.rstrip("/") + PAGE
    if base_url.rstrip("/") != BASE_URL:
        raise RuntimeError("The selected server is unavailable. Start that server, then reopen its URL.")
    if setup:
        require_repository()
        check_setup_location()
        print("Creating or resuming the local Frappe/ERPNext site. First installation takes several minutes…", flush=True)
        private_run([sys.executable, str(BACKEND / "scripts/setup-local.py")])
    else:
        resume_existing()
    deadline = time.monotonic() + 120
    while time.monotonic() < deadline:
        if healthy(base_url):
            return base_url.rstrip("/") + PAGE
        time.sleep(1)
    raise RuntimeError(
        "Sarathy has not become ready. Inspect Backend/artifacts/demo-launcher/launcher-private.log. "
        "If this is the first installation, run with --setup."
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--setup", action="store_true", help="Allow first installation/migration when the server is unavailable")
    parser.add_argument("--check", action="store_true", help="Check availability only; never starts or changes services")
    parser.add_argument("--no-open", action="store_true", help="Print the URL instead of opening a browser")
    parser.add_argument("--url", default=BASE_URL, help="Existing Sarathy server origin")
    args = parser.parse_args()
    url = urllib.parse.urlsplit(args.url)
    if url.scheme not in {"http", "https"} or not url.netloc or url.username or url.password or url.query or url.fragment or url.path not in {"", "/"}:
        parser.error("Use a plain HTTP/HTTPS server origin without credentials or a path.")
    if args.check and args.setup:
        parser.error("--check does not perform setup.")
    if args.check:
        if healthy(args.url):
            print("Sarathy ERPNext is ready: " + args.url.rstrip("/") + PAGE)
            return 0
        print("Sarathy ERPNext is not currently reachable.")
        return 1
    try:
        page = ensure_backend(setup=args.setup, base_url=args.url)
    except (OSError, RuntimeError, ValueError) as error:
        print("Could not open Sarathy ERPNext: " + str(error), file=sys.stderr)
        return 1
    print("Super Administrator: " + page)
    print("Demo login: platform@sarathy.demo")
    print("Demo password: Sarathy@123")
    print("Demo verification code: 246810")
    if not args.no_open:
        webbrowser.open(page, new=2)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
