"""Bundle native Desk frontend sources into the installable Frappe application.

Edit Frontend/erpnext-desk/src. Backend copies are deployment artifacts, allowing
Frappe to serve the UI without a separate React server or Node runtime.
"""

from pathlib import Path
import json
import shutil

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "Frontend/erpnext-desk/src"
APP = ROOT / "Backend/frappe-bench-app/sarathy/sarathy"
for source, destination in [
    ("platform.js", "public/js/platform.js"),
    ("platform.css", "public/css/platform.css"),
    ("page.js", "sarathy/page/sarathy_platform/sarathy_platform.js"),
]:
    target = APP / destination
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(SOURCE / source, target)
fonts = ROOT / "Frontend/mobile/assets/fonts"
for name in [
    "Poppins-Regular.ttf",
    "Poppins-Medium.ttf",
    "Poppins-SemiBold.ttf",
    "Poppins-Bold.ttf",
    "OFL.txt",
]:
    shutil.copyfile(fonts / name, APP / "public/fonts" / name)
shutil.copyfile(
    ROOT / "Frontend/mobile/assets/brand-mark.png", APP / "public/brand-mark.png"
)
package = ROOT / "Frontend/web/node_modules/maplibre-gl"
if package.exists():
    version = json.loads((package / "package.json").read_text())["version"]
    vendor = APP / "public/vendor"
    vendor.mkdir(exist_ok=True)
    for path in (package / "dist").glob("*.mjs"):
        text = path.read_text().replace(".mjs", ".js")
        text = "\n".join(
            x for x in text.splitlines() if not x.startswith("//# sourceMappingURL=")
        )
        (vendor / (path.stem + ".js")).write_text(text + "\n")
    shutil.copyfile(package / "dist/maplibre-gl.css", vendor / "maplibre-gl.css")
    shutil.copyfile(package / "LICENSE.txt", vendor / "maplibre-LICENSE.txt")
    (vendor / "version.json").write_text(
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
else:
    print(
        "Using already-packaged MapLibre assets; npm dependency is not installed locally."
    )
print("Sarathy Desk sources and assets copied into the Frappe deployment package.")
