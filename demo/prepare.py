#!/usr/bin/env python3
"""Refresh demo artifacts from source and an explicitly supplied offline APK."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import zipfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apk', type=Path, required=True,
                        help='Tested APK built with SARATHY_OFFLINE_DEMO=true')
    parser.add_argument('--skip-web-build', action='store_true',
                        help='Use existing dist-demo and demo/desktop-admin builds')
    args = parser.parse_args()
    apk = args.apk.resolve()
    if not apk.is_file():
        parser.error(f'APK not found: {apk}')
    web = ROOT / 'Frontend/web'
    if not args.skip_web_build:
        subprocess.run(['npm', 'ci'], cwd=web, check=True)
        subprocess.run(['npm', 'run', 'build:demo'], cwd=web, check=True)
        connected_env = {**os.environ, 'VITE_OFFLINE_DEMO': 'false',
                         'VITE_API_PROVIDER': 'frappe', 'VITE_API_BASE_URL': '.'}
        subprocess.run(['npm', 'run', 'build', '--', '--outDir', '../../demo/desktop-admin', '--emptyOutDir'],
                       cwd=web, env=connected_env, check=True)
    for folder in [web / 'dist-demo', HERE / 'desktop-admin']:
        if not (folder / 'index.html').is_file():
            parser.error(f'Missing web build: {folder}')
    offline = HERE / 'offline-web'
    if offline.exists():
        shutil.rmtree(offline)
    shutil.copytree(web / 'dist-demo', offline)
    android = HERE / 'android'
    android.mkdir(exist_ok=True)
    target = android / 'sarathy-offline-demo-1.3.0.apk'
    if apk != target.resolve():
        shutil.copy2(apk, target)
    metadata = {
        'version': '1.3.0-offline',
        'androidPackage': 'in.sarathy.schooldemo.offline',
        'apk': str(target.relative_to(HERE)),
        'apkSha256': digest(target),
        'launch': 'python3 demo/start.py',
        'home': 'http://127.0.0.1:8765/start',
        'offlineWeb': 'http://127.0.0.1:8765/',
        'connectedSchoolAdmin': 'http://127.0.0.1:8766/',
        'nativeERPNext': 'http://127.0.0.1:8001/desk/sarathy-platform',
    }
    (HERE / 'build-info.json').write_text(json.dumps(metadata, indent=2) + '\n')
    paths = sorted(p for p in HERE.rglob('*') if p.is_file()
                   and not set(p.relative_to(HERE).parts).intersection({'runtime', '__pycache__'})
                   and p.suffix != '.zip' and p.name != 'SHA256SUMS'
                   and (p.suffix != '.apk' or p == target))
    (HERE / 'SHA256SUMS').write_text(''.join(
        f'{digest(path)}  {path.relative_to(HERE).as_posix()}\n' for path in paths))
    bundle = HERE / 'sarathy-demo-ready-1.3.0.zip'
    with zipfile.ZipFile(bundle, 'w', zipfile.ZIP_DEFLATED) as archive:
        for path in [*paths, HERE / 'SHA256SUMS']:
            archive.write(path, path.relative_to(ROOT))
    print(f'Ready: {HERE}\nLaunch: python3 demo/start.py\nPortable offline bundle: {bundle}')
    print('Actual ERPNext requires the repository Backend folder and local Docker installation.')


if __name__ == '__main__':
    main()
