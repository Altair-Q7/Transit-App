# Repository cleanup and CI

The cleanup starts from `f55e3f7` (Version 0.1: Foundation Implemented). A complete
Git bundle and ref record were backed up before implementation. Cleanup does not
rewrite Git history, remove contributor credit, change database volumes or edit
the original requirements, design references, branding and retained test evidence.

## What was removed from the active tree

- Four unused MapLibre files: the development entry and worker, plus two empty
  shared shims. Native Desk imports the production entry. That entry selects the
  production worker because its own filename does not end in `-dev.js`. Both
  production modules, their CSS, version metadata and BSD licence remain.
- The unused React font/image duplicates and generated `tsconfig.tsbuildinfo`:
  three files, **3,324,822 bytes**, archived and individually hash-verified before
  removal. The active fonts and used images remain bundled.
- The retired `Backend/prototypes/fastapi/` source and its duplicate certificate
  images. Before removing it, all **24 files, 9,546,399 bytes** were archived and
  individually verified by SHA-256. The archive is retained in the external
  pre-cleanup backup alongside the full Git bundle. Its SHA-256 is
  `d6c83668a4066cf822c06f24c9f382173e000ba0ff42fab1aad2862090bb9869`.

The original `Docs/`, `Design/`, `Assets/` and `Test Results/` contents were compared
by relative path and SHA-256 and preserved. The active connected backend, database
configuration and data remain separate from all disposable QA environments.

The before-cleanup tracked tree had **419 files totalling 100,087,860 bytes**.
The 31 archived/unused/generated source removals total **16,756,446 bytes**, before
new demo/CI source. Working
directories, Git object storage and a checkout's tracked source are different
measurements. This is a normal forward commit: it reduces active source checkout
size, while old files remain recoverable in Git history. It does not purge history.
After adding the offline state, tests, CI and demo launchers, the tracked source
is approximately **83.5 MB across 424 files**, a net reduction of about **16.6 MB**.
Prepared APK/ZIP/build folders remain local or release assets rather than Git blobs.

## Recover the archived prototype

The source is available at the original commit even after the active copy is
removed. Recover it into a separate directory to avoid overwriting current work:

```bash
mkdir -p /tmp/sarathy-recovered-prototype
git archive f55e3f7 Backend/prototypes/fastapi | tar -x -C /tmp/sarathy-recovered-prototype
```

The external backup also contains `retired-fastapi-prototype.tar.gz` and
`retired-fastapi-prototype-manifest.json`. The manifest records every archived
path, byte count and content hash. Earlier blueprint documents remain historical
records and may name the original prototype location.

## Keep generated output out of Git

Node dependencies, Python environments, Flutter/Gradle output, React builds,
tool caches, signing keys and APK/AAB/web release archives are ignored. The source,
tests, lockfiles and release checksums stay tracked. Downloadable builds are
published as GitHub Actions artifacts or local release files. Necessary runtime
assets remain packaged so the backend image and offline clients are self-contained.

`Backend/scripts/sync-desk-assets.py` now copies only MapLibre's production entry
and worker rather than every development bundle. Its `--check` mode recreates
expected assets in a temporary directory and compares bytes without changing the
repository. CI fails if frontend authoring sources and packaged Desk copies drift.

## GitHub workflow

The workflow uses the current case-sensitive folders:

| Job | Checks |
| --- | --- |
| Flutter | `Frontend/mobile/`; locked dependencies, analysis, tests and offline release APK |
| React and Desk | `Frontend/web/`; tests, connected/default build, offline demo build and packaged Desk comparison |
| Frappe backend | `Backend/scripts/ci-backend.py`; real ERPNext/MariaDB/Redis installation, repeat bootstrap and four integration suites |
| Ready demo | Waits for all three checks, then packages the APK, both websites and launchers in `demo/` into a downloadable ZIP |

The backend runner generates its own `sarathy-ci-*` project, secrets and image.
There are no source bind mounts or published backend ports. Tests use disposable
UUID schools; cleanup targets only the project that invocation created. Private
bench diagnostics are never printed or uploaded because they can expose database
credentials. A safe JSON summary records passing groups or the failed stage.

The workflow no longer references the removed `sarathy_app/`, lowercase `backend/`
or `render.yaml` paths. The current Frappe backend is hosted through its Docker
definitions rather than the retired Render/FastAPI blueprint.
