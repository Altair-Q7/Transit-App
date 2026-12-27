"""Install and test the real backend in a disposable, isolated Docker project.

Requires Docker Compose. This never uses the local `sarathy` project, its ports,
site or volumes. Bench diagnostics stay in a private local folder because native
tracebacks can contain credentials. Only safe PASS summaries reach CI output.
"""

import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
STAMP = time.strftime("%Y%m%d%H%M%S", time.gmtime()) + "-" + secrets.token_hex(3)
PROJECT = "sarathy-ci-" + STAMP
FOLDER = ROOT / "artifacts" / PROJECT
FOLDER.mkdir(parents=True, mode=0o700)
LOG = FOLDER / "diagnostics-private.log"
LOG.touch(mode=0o600)
LOG.chmod(0o600)
REPORT = {"project": PROJECT, "ok": False, "suites": {}, "checks": []}
stage = "initialisation"
created = False
container = None


def run(command, *, capture=False):
    with LOG.open("a") as output:
        result = subprocess.run(
            command,
            cwd=ROOT.parent,
            text=True,
            stdout=subprocess.PIPE if capture else output,
            stderr=output,
        )
        if capture:
            output.write(result.stdout)
    if result.returncode:
        raise RuntimeError("Command failed during " + stage)
    return result.stdout if capture else None


def passed(label):
    REPORT["checks"].append(label)
    print("PASS " + label, flush=True)


env = FOLDER / "isolated.env"
values = {
    "MARIADB_ROOT_PASSWORD": secrets.token_urlsafe(36),
    "SARATHY_ADMIN_PASSWORD": secrets.token_urlsafe(36),
    "SARATHY_TOKEN_SECRET": secrets.token_urlsafe(36),
    "SARATHY_IMAGE": "sarathy-ci:" + STAMP,
    "SARATHY_DOMAIN": "ci.invalid",
}
if os.environ.get("GITHUB_ACTIONS") == "true":
    for name in ["MARIADB_ROOT_PASSWORD", "SARATHY_ADMIN_PASSWORD", "SARATHY_TOKEN_SECRET"]:
        print("::add-mask::" + values[name], flush=True)
env.write_text("\n".join(name + "=" + value for name, value in values.items()) + "\n")
env.chmod(0o600)
compose = [
    "docker", "compose", "--project-name", PROJECT, "--env-file", str(env),
    "-f", str(ROOT / "deploy/compose.production.yml"),
]
try:
    stage = "build source-packaged image"
    run([
        "docker", "build", "-f", str(ROOT / "deploy/Dockerfile"),
        "-t", values["SARATHY_IMAGE"], str(ROOT),
    ])
    passed("source-packaged backend image builds")
    stage = "create isolated services"
    assert not run(compose + ["ps", "-a", "-q"], capture=True).strip()
    created = True
    run(compose + ["up", "-d", "db", "redis-cache", "redis-queue", "backend"])
    container = run(compose + ["ps", "-q", "backend"], capture=True).strip()
    metadata = json.loads(run(["docker", "inspect", container], capture=True))[0]
    assert metadata["Config"]["Labels"]["com.docker.compose.project"] == PROJECT
    assert not any(mount["Type"] == "bind" for mount in metadata["Mounts"])
    assert not metadata["HostConfig"].get("PortBindings")
    passed("isolated backend has no source bind mount or published port")
    stage = "install and repeat bootstrap"
    run([
        "docker", "cp", str(ROOT / "scripts/bootstrap-site.py"),
        container + ":/tmp/bootstrap-sarathy.py",
    ])
    for _ in range(2):
        run([
            "docker", "exec", "--env-file", str(env), container,
            "python", "/tmp/bootstrap-sarathy.py",
        ])
    passed("fresh ERPNext/Sarathy install and repeated migration succeed")
    run(["docker", "kill", "--signal", "HUP", container])
    stage = "wait for application HTTP"
    ready = False
    for _ in range(60):
        result = subprocess.run(
            [
                "docker", "exec", container, "python", "-c",
                "import urllib.request; urllib.request.urlopen(urllib.request.Request("
                "'http://127.0.0.1:8000/api/method/frappe.ping',"
                "headers={'Host':'sarathy.local'}),timeout=2).read()",
            ],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        if result.returncode == 0:
            ready = True
            break
        time.sleep(1)
    assert ready, "Frappe HTTP did not become ready"
    passed("Frappe HTTP is ready for real authentication regressions")
    for suite in ["identity", "tracking", "workflows", "platform_desk"]:
        stage = suite + " integration tests"
        destination = "/tmp/sarathy-qa-" + suite + ".py"
        run(["docker", "cp", str(ROOT / "tests" / (suite + ".py")), container + ":" + destination])
        output = run(
            [
                "docker", "exec", "-e", "SARATHY_DESK_HTTP_BASE=http://127.0.0.1:8000",
                "-w", "/home/frappe/frappe-bench/sites", container,
                "/home/frappe/frappe-bench/env/bin/python", destination,
            ],
            capture=True,
        )
        summary = [line for line in output.splitlines() if line.startswith(("PASS ", " -"))]
        if not any(line.startswith("PASS ") for line in summary):
            raise RuntimeError("Test suite produced no PASS summary")
        REPORT["suites"][suite] = summary
        for line in summary:
            print(line, flush=True)
    REPORT["ok"] = True
except Exception as error:
    REPORT.update(failedStage=stage, failureType=type(error).__name__)
    print("Backend CI failed during " + stage + ". Private diagnostics: " + str(LOG), file=sys.stderr)
finally:
    if container and not REPORT["ok"]:
        # Keep the inner bench diagnostics locally before removing this test
        # container. They may contain secrets, so they are never printed/uploaded.
        private_setup_log = FOLDER / "setup-private.log"
        with LOG.open("a") as output:
            subprocess.run(
                ["docker", "cp", container + ":/tmp/sarathy-setup-private.log", str(private_setup_log)],
                stdout=output, stderr=output,
            )
        if private_setup_log.exists():
            private_setup_log.chmod(0o600)
    if created:
        # This generated project was empty before creation. Its database/site
        # volumes contain only this invocation's disposable test records.
        with LOG.open("a") as output:
            cleanup = subprocess.run(compose + ["down", "--volumes"], stdout=output, stderr=output)
        REPORT["cleanedIsolatedResources"] = cleanup.returncode == 0
        if cleanup.returncode:
            REPORT["ok"] = False
            print("Isolated CI resource cleanup failed; inspect private diagnostics.", file=sys.stderr)
    (FOLDER / "summary.json").write_text(json.dumps(REPORT, indent=2) + "\n")
    print("Safe backend summary: " + str(FOLDER / "summary.json"), flush=True)
if not REPORT["ok"]:
    raise SystemExit(1)
