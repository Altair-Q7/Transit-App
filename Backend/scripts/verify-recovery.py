"""Prove a native SQL/files/config backup in a new isolated Docker project.

Never restores over the local or production Sarathy site. Temporary resources
are retained for inspection; only the generated project may be cleaned up.
Run after creating a backup and stopping other QA mutations.
"""

import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import secrets
import subprocess
import sys
import time
import traceback


ROOT = Path(__file__).resolve().parents[1]
REPOSITORY = ROOT.parent
ARTIFACTS = ROOT / "artifacts"
STAMP = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S")
PARSER = argparse.ArgumentParser(description=__doc__)
PARSER.add_argument("--backup", required=True, type=Path)
PARSER.add_argument("--source-container", default="sarathy-backend-1")
PARSER.add_argument("--image", default="sarathy-recovery-check:" + STAMP)
PARSER.add_argument("--build", action="store_true")
ARGS = PARSER.parse_args()
BACKUP = ARGS.backup.resolve()
if not BACKUP.is_dir() or BACKUP.parent != (ARTIFACTS / "backups").resolve():
    PARSER.error("Choose a private backup folder under Backend/artifacts/backups.")

PROJECT = "sarathy-release-check-" + STAMP
FOLDER = ARTIFACTS / PROJECT
FOLDER.mkdir(parents=True, mode=0o700)
LOG = FOLDER / "recovery-private.log"
LOG.touch(mode=0o600)
LOG.chmod(0o600)
REPORT = {"ok": False, "date": datetime.now(timezone.utc).isoformat(), "project": PROJECT,
          "image": ARGS.image, "backup": BACKUP.name, "checks": [], "limits": [
              "Local isolated recovery only; no off-server storage, DNS, TLS or SMTP delivery verified.",
              "Source was read for comparison; no restore or volume mutation touched the source stack."]}
CURRENT_STAGE = "initialise"


def run(args, *, stdin=None, capture=False):
    with LOG.open("a") as output:
        result = subprocess.run(args, cwd=REPOSITORY, input=stdin, text=True,
                                stdout=subprocess.PIPE if capture else output,
                                stderr=output)
        if capture:
            output.write(result.stdout)
    if result.returncode:
        raise RuntimeError("Command failed during " + CURRENT_STAGE)
    return result.stdout if capture else None


def check(label):
    REPORT["checks"].append(label)
    print("PASS " + label, flush=True)


def code(container, content):
    output = run(["docker", "exec", "-i", "-w", "/home/frappe/frappe-bench/sites", container,
                  "/home/frappe/frappe-bench/env/bin/python", "-"], stdin=content, capture=True)
    values = [line[len("RECOVERY_JSON="):] for line in output.splitlines() if line.startswith("RECOVERY_JSON=")]
    return json.loads(values[-1]) if values else None


MANIFEST = r'''
import hashlib, json
from pathlib import Path
import frappe
frappe.init(site="sarathy.local"); frappe.connect(); frappe.set_user("Administrator")
school=frappe.db.get_value("Sarathy School", {"title": "St. Carlos Higher Secondary School"}, "name")
assert school, "Persistent demonstration school missing"
names=frappe.get_all("DocType", filters={"module":"Sarathy"}, pluck="name")
counts={}
for name in sorted(names):
    if name in {"Sarathy Session", "Sarathy Challenge", "Sarathy Rate Limit", "Sarathy Audit Event", "Sarathy Command Receipt", "Sarathy Notification Read", "Sarathy Crew Presence", "Sarathy Tracking Session", "Sarathy Location Sample"}:
        continue
    meta=frappe.get_meta(name)
    if name=="Sarathy School": counts[name]=int(bool(school))
    elif meta.has_field("school"): counts[name]=frappe.db.count(name, {"school":school})
files=[]
for d in frappe.get_all("Sarathy Document", filters={"school":school}, fields=["name","file"]):
    if not d.file: continue
    native=frappe.db.get_value("File", {"file_url":d.file,"is_private":1,"attached_to_doctype":"Sarathy Document","attached_to_name":d.name}, "name")
    if not native: continue
    data=frappe.get_doc("File",native).get_content()
    if isinstance(data,str): data=data.encode()
    files.append({"document":d.name,"sha256":hashlib.sha256(data).hexdigest(),"bytes":len(data)})
assert files, "No private document bytes found for recovery comparison"
result={"school":school,"docTypes":len(names),"counts":counts,"files":sorted(files,key=lambda x:x["document"])}
print("RECOVERY_JSON="+json.dumps(result,sort_keys=True)); frappe.destroy()
'''

HTTP_CHECK = r'''
import hashlib,json,time,urllib.request,urllib.parse,urllib.error
from pathlib import Path
manifest=json.loads(Path("/tmp/recovery-manifest.json").read_text())
def request(path, body=None, token=None):
    headers={"Host":"sarathy.local"}
    if body is not None: headers["Content-Type"]="application/json"
    if token: headers["Authorization"]="Bearer "+token
    data=json.dumps(body).encode() if body is not None else None
    with urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:8000"+path,data=data,headers=headers),timeout=45) as r:
        content=r.read()
    return json.loads(content)["message"] if body is not None else content
rpc="/api/method/sarathy.api.dispatch"
issued=request(rpc,{"path":"/auth/login","method":"POST","body":{"contact":"admin@stcarlos.demo","password":"Sarathy@123"}})
assert issued.get("demoCode"), "Demonstration MFA challenge unavailable"
session=request(rpc,{"path":"/auth/verify","method":"POST","body":{"challengeId":issued["challengeId"],"code":issued["demoCode"]}})
token=session["accessToken"]
workspace=request(rpc,{"path":"/workspace","method":"GET","body":{}},token)
assert workspace["school"]["id"]==manifest["school"]
sample=manifest["files"][0]
data=request("/api/method/sarathy.api.download_document?"+urllib.parse.urlencode({"document_id":sample["document"]}),token=token)
assert hashlib.sha256(data).hexdigest()==sample["sha256"] and len(data)==sample["bytes"]
print("RECOVERY_JSON="+json.dumps({"login":True,"workspaceSchool":True,"privateDownloadBytes":len(data),"privateDownloadSha256":sample["sha256"]}))
'''

try:
    CURRENT_STAGE = "read source comparison"
    source = code(ARGS.source_container, MANIFEST)
    (FOLDER / "source-manifest-private.json").write_text(json.dumps(source, indent=2))
    (FOLDER / "source-manifest-private.json").chmod(0o600)
    REPORT["sourceCounts"] = source["counts"]
    REPORT["privateFileCount"] = len(source["files"])
    check("Read stable demonstration-school counts and private document hashes from the source")

    env = FOLDER / "isolated.env"
    env.write_text("\n".join([
        "MARIADB_ROOT_PASSWORD=" + secrets.token_urlsafe(36),
        "SARATHY_ADMIN_PASSWORD=" + secrets.token_urlsafe(36),
        "SARATHY_TOKEN_SECRET=" + secrets.token_urlsafe(36),
        "SARATHY_DOMAIN=recovery.invalid", "SARATHY_IMAGE=" + ARGS.image]) + "\n")
    env.chmod(0o600)
    compose = ["docker", "compose", "--project-name", PROJECT, "--env-file", str(env),
               "-f", str(ROOT / "deploy/compose.production.yml")]
    if ARGS.build:
        CURRENT_STAGE = "build final production image"
        run(["docker", "build", "-f", str(ROOT / "deploy/Dockerfile"), "-t", ARGS.image, str(ROOT)])
        check("Built the source-packaged production image")

    CURRENT_STAGE = "create isolated services"
    run(compose + ["up", "-d", "db", "redis-cache", "redis-queue", "backend"])
    container = run(compose + ["ps", "-q", "backend"], capture=True).strip()
    metadata = json.loads(run(["docker", "inspect", container], capture=True))[0]
    assert metadata["Config"]["Labels"]["com.docker.compose.project"] == PROJECT
    assert not any(m["Type"] == "bind" for m in metadata["Mounts"])
    assert not metadata["HostConfig"].get("PortBindings")
    REPORT["imageId"] = metadata["Image"]
    check("Fresh isolated production services have no source bind mount or published backend port")

    CURRENT_STAGE = "fresh site installation"
    run(["docker", "cp", str(ROOT / "scripts/bootstrap-site.py"), container + ":/tmp/bootstrap-sarathy.py"])
    run(["docker", "exec", "--env-file", str(env), container, "python", "/tmp/bootstrap-sarathy.py"])
    fresh = code(container, MANIFEST)
    assert fresh["docTypes"] == source["docTypes"] == 24
    check("Fresh image installs ERPNext and all 24 custom DocTypes with the permanent demo school")
    CURRENT_STAGE = "repeat bootstrap without resetting records"
    run(["docker", "exec", "--env-file", str(env), container, "python", "/tmp/bootstrap-sarathy.py"])
    repeated = code(container, MANIFEST)
    assert repeated == fresh
    check("Repeated bootstrap/migration preserves demonstration records and private file bytes")

    CURRENT_STAGE = "select complete backup set"
    sql = sorted(BACKUP.glob("*-database.sql.gz"))[-1]
    stem = sql.name.removesuffix("-database.sql.gz")
    public = BACKUP / (stem + "-files.tar")
    private = BACKUP / (stem + "-private-files.tar")
    config = BACKUP / (stem + "-site_config_backup.json")
    assert all(p.is_file() for p in [sql, public, private, config])
    REPORT["backupSet"] = stem
    for file in [sql, public, private, config]:
        run(["docker", "cp", str(file), container + ":/tmp/" + file.name])

    CURRENT_STAGE = "isolated database and files restore"
    restore = r'''
import json,os,subprocess
from pathlib import Path
base=Path("/home/frappe/frappe-bench/sites/sarathy.local/site_config.json")
before=json.loads(base.read_text())
command=["bench","--site","sarathy.local","restore",SQL,"--db-root-password",os.environ["MARIADB_ROOT_PASSWORD"],"--with-public-files",PUBLIC,"--with-private-files",PRIVATE]
subprocess.run(command,check=True,cwd="/home/frappe/frappe-bench")
after=json.loads(base.read_text())
source=json.loads(Path(CONFIG).read_text())
connection={key:after[key] for key in ["db_name","db_password","db_type","db_user","db_host","db_port"] if key in after}
for key,value in source.items():
    if key not in {"db_name","db_password","db_type","db_user","db_host","db_port"}: after[key]=value
after.update(connection)
after["developer_mode"]=0; after["allow_tests"]=False
base.write_text(json.dumps(after,indent=2));base.chmod(0o600)
assert after["db_name"]==before["db_name"]
assert after.get("encryption_key")==source.get("encryption_key")
assert after.get("sarathy_token_secret")==source.get("sarathy_token_secret")
subprocess.run(["bench","--site","sarathy.local","migrate"],check=True,cwd="/home/frappe/frappe-bench")
'''
    restore = ("SQL=" + repr("/tmp/" + sql.name) + "\nPUBLIC=" + repr("/tmp/" + public.name)
               + "\nPRIVATE=" + repr("/tmp/" + private.name) + "\nCONFIG=" + repr("/tmp/" + config.name) + "\n" + restore)
    run(["docker", "exec", "-i", "--env-file", str(env), container, "python", "-"], stdin=restore)
    restored = code(container, MANIFEST)
    assert restored == source, "Restored school counts/file hashes differ from the source baseline"
    check("Native SQL/public/private restore and migration preserve St. Carlos counts and every selected private file hash")
    check("Site encryption/token keys restored while destination database connection remains isolated")

    manifest = FOLDER / "restored-manifest-private.json"
    manifest.write_text(json.dumps(restored,indent=2));manifest.chmod(0o600)
    run(["docker","cp",str(manifest),container+":/tmp/recovery-manifest.json"])
    CURRENT_STAGE = "restart persistence and HTTP proof"
    run(compose + ["restart", "backend"])
    # Poll actual Frappe HTTP readiness without arbitrary long sleeps.
    ready = False
    for _ in range(45):
        result = subprocess.run(["docker","exec",container,"python","-c",
             "import urllib.request; urllib.request.urlopen(urllib.request.Request('http://127.0.0.1:8000/api/method/frappe.ping',headers={'Host':'sarathy.local'}),timeout=2).read()"],
             stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        if result.returncode == 0:
            ready = True;break
        time.sleep(1)
    assert ready, "Restored HTTP service did not become ready"
    restarted = code(container,MANIFEST)
    assert restarted == restored
    check("Backend restart retains restored school records and private bytes")
    proof = code(container,HTTP_CHECK)
    REPORT["httpProof"] = proof
    assert proof["login"] and proof["workspaceSchool"]
    check("Restored account password/MFA, scoped workspace and authenticated private-file byte download work over real HTTP")
    REPORT["ok"] = True
except Exception as error:
    with LOG.open("a") as output:
        traceback.print_exc(file=output)
    REPORT["failedStage"] = CURRENT_STAGE
    REPORT["failureType"] = type(error).__name__
    print("Recovery check failed during " + CURRENT_STAGE + "; see private log " + str(LOG), file=sys.stderr)
finally:
    REPORT["finished"] = datetime.now(timezone.utc).isoformat()
    REPORT["privateLogs"] = str(LOG.relative_to(ROOT))
    REPORT["cleanup"] = "Only the isolated " + PROJECT + " project may be removed; source/production volumes must be preserved."
    destination = ARTIFACTS / "recovery-check.json"
    destination.write_text(json.dumps(REPORT,indent=2)+"\n")
    (FOLDER / "recovery-check.json").write_text(json.dumps(REPORT,indent=2)+"\n")
    print("Recovery summary: " + str(destination),flush=True)
if not REPORT["ok"]:
    raise SystemExit(1)
