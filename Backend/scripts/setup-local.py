"""One command to create or resume the isolated local Frappe/ERPNext workspace."""

from pathlib import Path
import secrets
import subprocess

ROOT = Path(__file__).resolve().parents[1]
secrets_path = ROOT / ".env.frappe"
if not secrets_path.exists():
    secrets_path.write_text(
        "\n".join(
            f"{k}={secrets.token_urlsafe(36)}"
            for k in [
                "MARIADB_ROOT_PASSWORD",
                "SARATHY_ADMIN_PASSWORD",
                "SARATHY_TOKEN_SECRET",
            ]
        )
        + "\n"
    )
secrets_path.chmod(0o600)
compose = [
    "docker",
    "compose",
    "--env-file",
    str(secrets_path),
    "-f",
    str(ROOT / "deploy/compose.local.yml"),
]
subprocess.run(["python", str(ROOT / "scripts/sync-desk-assets.py")], check=True)
subprocess.run(
    [
        "docker",
        "build",
        "-f",
        str(ROOT / "deploy/Dockerfile"),
        "-t",
        "sarathy-backend:0.2.0",
        str(ROOT),
    ],
    check=True,
)
subprocess.run(
    compose + ["up", "-d", "db", "redis-cache", "redis-queue", "backend"], check=True
)
container = subprocess.check_output(
    compose + ["ps", "-q", "backend"], text=True
).strip()
subprocess.run(
    [
        "docker",
        "cp",
        str(ROOT / "scripts/bootstrap-site.py"),
        container + ":/tmp/bootstrap-sarathy.py",
    ],
    check=True,
)
subprocess.run(
    [
        "docker",
        "exec",
        "--env-file",
        str(secrets_path),
        container,
        "python",
        "/tmp/bootstrap-sarathy.py",
    ],
    check=True,
)
# Reload workers so code and changed hooks are visible without touching other apps.
subprocess.run(
    ["docker", "kill", "--signal", "HUP", container],
    check=True,
    stdout=subprocess.DEVNULL,
)
subprocess.run(
    compose + ["up", "-d", "websocket", "worker", "scheduler", "gateway"], check=True
)
print("Sarathy API and ERPNext: http://127.0.0.1:8001")
print("This command preserves all existing database/site volumes.")
