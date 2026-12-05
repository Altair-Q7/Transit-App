"""Configure deployment URLs or Geoapify privately; never print credentials."""

import argparse
import getpass
import json
import subprocess
from pathlib import Path
from urllib.parse import urlsplit

p = argparse.ArgumentParser(description=__doc__)
p.add_argument("--production", action="store_true")
p.add_argument("--public-url")
p.add_argument("--web-origin", action="append", default=[])
p.add_argument("--geoapify", action="store_true")
args = p.parse_args()
changes = {}
for value in ([args.public_url] if args.public_url else []) + args.web_origin:
    url = urlsplit(value)
    local = url.hostname in {"localhost", "127.0.0.1"}
    if (
        url.scheme not in ({"http", "https"} if local else {"https"})
        or not url.netloc
        or url.username
        or url.password
    ):
        p.error("Use HTTPS for public deployment URLs.")
if args.public_url:
    changes["host_name"] = args.public_url.rstrip("/")
if args.web_origin:
    changes["allow_cors"] = [x.rstrip("/") for x in args.web_origin]
    changes["allowed_referrers"] = changes["allow_cors"]
if args.geoapify:
    changes["geoapify_api_key"] = getpass.getpass("Geoapify API key (hidden): ").strip()
if args.production:
    changes.update({"developer_mode": 0, "allow_tests": False})
if not changes:
    p.error("Choose a URL, web origin, or --geoapify.")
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
    p.error("Start the backend first.")
code = """import json,sys;from pathlib import Path
p=Path('/home/frappe/frappe-bench/sites/sarathy.local/site_config.json')
x=json.loads(p.read_text());x.update(json.load(sys.stdin));p.write_text(json.dumps(x,indent=2));p.chmod(0o600)
"""
subprocess.run(
    ["docker", "exec", "-i", container, "python", "-c", code],
    input=json.dumps(changes),
    text=True,
    check=True,
)
subprocess.run(
    compose
    + ["exec", "-T", "backend", "bench", "--site", "sarathy.local", "clear-cache"],
    check=True,
)
subprocess.run(
    ["docker", "kill", "--signal", "HUP", container],
    check=True,
    stdout=subprocess.DEVNULL,
)
print("Site configuration updated. No secret values were printed.")
