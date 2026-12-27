"""Package native Desk sources, or check that checked-in copies are current.

Edit Frontend/erpnext-desk/src. Run after npm ci in Frontend/web to reproduce the
locked MapLibre runtime. A backend-only setup may retain its packaged vendor
files when Node dependencies are absent. --check requires the locked package.
"""

import argparse
import json
from pathlib import Path
import re
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / "Backend/frappe-bench-app/sarathy/sarathy"
SOURCE = ROOT / "Frontend/erpnext-desk/src"
PACKAGE = ROOT / "Frontend/web/node_modules/maplibre-gl"
RUNTIME_MODULES = ["maplibre-gl.mjs", "maplibre-gl-worker.mjs"]
OBSOLETE_MODULES = [
    "maplibre-gl-dev.js",
    "maplibre-gl-worker-dev.js",
    "maplibre-gl-shared-dev.js",
    "maplibre-gl-shared.js",
]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--check", action="store_true", help="Compare without modifying files")
args = parser.parse_args()


def populate(destination):
    files = []

    def copy(source, relative):
        target = destination / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, target)
        files.append(relative)

    for source, relative in [
        ("platform.js", "public/js/platform.js"),
        ("platform.css", "public/css/platform.css"),
        ("page.js", "sarathy/page/sarathy_platform/sarathy_platform.js"),
    ]:
        copy(SOURCE / source, relative)
    for name in [
        "Poppins-Regular.ttf",
        "Poppins-Medium.ttf",
        "Poppins-SemiBold.ttf",
        "Poppins-Bold.ttf",
        "OFL.txt",
    ]:
        copy(ROOT / "Frontend/mobile/assets/fonts" / name, "public/fonts/" + name)
    copy(ROOT / "Frontend/mobile/assets/brand-mark.png", "public/brand-mark.png")
    if not PACKAGE.exists():
        if args.check:
            parser.error("Run npm ci in Frontend/web before checking vendor reproducibility.")
        print("Using already-packaged MapLibre runtime; Node dependency is not installed.")
        return files
    version = json.loads((PACKAGE / "package.json").read_text())["version"]
    vendor = destination / "public/vendor"
    vendor.mkdir(parents=True, exist_ok=True)
    # The minified entry chooses worker-dev only when its own URL ends -dev.js.
    # Desk always imports maplibre-gl.js, which uses maplibre-gl-worker.js.
    # No shared chunk is imported by these two self-contained runtime modules.
    for name in RUNTIME_MODULES:
        text = (PACKAGE / "dist" / name).read_text().replace(".mjs", ".js")
        relative_imports = re.findall(
            r"(?:from\s*|import\s*\()\s*[\"'](\.[^\"']+)[\"']", text
        )
        allowed = {"./" + Path(module).stem + ".js" for module in RUNTIME_MODULES}
        unknown = sorted(set(relative_imports) - allowed)
        if unknown:
            raise SystemExit(
                "MapLibre has new runtime imports; review the package whitelist before upgrading: "
                + ", ".join(unknown)
            )
        text = "\n".join(
            line for line in text.splitlines() if not line.startswith("//# sourceMappingURL=")
        )
        relative = "public/vendor/" + Path(name).stem + ".js"
        (destination / relative).write_text(text + "\n")
        files.append(relative)
    copy(PACKAGE / "dist/maplibre-gl.css", "public/vendor/maplibre-gl.css")
    copy(PACKAGE / "LICENSE.txt", "public/vendor/maplibre-LICENSE.txt")
    relative = "public/vendor/version.json"
    (destination / relative).write_text(
        json.dumps(
            {
                "package": "maplibre-gl",
                "version": version,
                "license": "BSD-3-Clause",
                "esmSuffix": "renamed to .js for nginx MIME compatibility",
            },
            indent=2,
        )
        + "\n"
    )
    files.append(relative)
    return files


if args.check:
    with tempfile.TemporaryDirectory(prefix="sarathy-desk-check-") as folder:
        staging = Path(folder)
        expected = populate(staging)
        mismatches = [
            relative
            for relative in expected
            if not (APP / relative).is_file()
            or (APP / relative).read_bytes() != (staging / relative).read_bytes()
        ]
        mismatches.extend(
            "public/vendor/" + name
            for name in OBSOLETE_MODULES
            if (APP / "public/vendor" / name).exists()
        )
        if mismatches:
            raise SystemExit(
                "Packaged Desk assets are stale. Run Backend/scripts/sync-desk-assets.py:\n"
                + "\n".join(mismatches)
            )
    print("Packaged Desk sources, fonts and locked MapLibre runtime match.")
else:
    populate(APP)
    for name in OBSOLETE_MODULES:
        (APP / "public/vendor" / name).unlink(missing_ok=True)
    print("Sarathy Desk sources and runtime assets copied into the Frappe package.")
