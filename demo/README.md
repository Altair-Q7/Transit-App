# Sarathy — ready-to-use demo

This is the everyday demo folder. The prepared APK and websites live here, so
starting a presentation needs no Flutter, Node, build command or Internet.
Python 3 runs the small local launcher. Actual ERPNext additionally needs Docker.

## Start

1. Open this folder and run **START-DEMO.sh** on Linux/macOS or **START-DEMO.cmd**
   on Windows. If your file manager opens scripts as text, run `python3 demo/start.py`
   from the repository root (Windows: `py -3 demo/start.py`).
2. A browser opens **http://127.0.0.1:8765/start** with the APK download and all
   three workspace links. Keep the terminal window open.
3. For the Android demo, install `android/sarathy-offline-demo-1.3.0.apk` on the
   phone. The launcher also has a download button. The app is named **Sarathy Demo**
   and installs alongside the connected app, without replacing it.

The local launcher remains accessible while it runs. Closing it stops only these
two demo websites; it does not erase browser, phone or ERPNext data. It does not
publish a public website or keep a sleeping computer awake.

## Choose the right workspace

| Entry | Works without Internet | Saved data |
| --- | --- | --- |
| Android **Sarathy Demo** | Yes, immediately after installing the APK | SQLite on that phone; all five roles share it |
| **Offline website** | Yes; bundled app, fonts and illustrative map | This browser's local storage; School and Platform roles share it |
| **ERPNext Super Admin** | Local ERPNext must be running; initial Docker installation/download needs Internet | Persistent MariaDB/site Docker volumes |
| **Connected School Admin** | Local ERPNext must be running; map providers may need Internet | The same database as native ERPNext |

The offline Platform Administrator is a React demonstration. The separately
labelled **ERPNext Super Admin** opens the actual custom native ERPNext Desk.
These are different environments. Offline phone/browser copies do not sync with
each other or the server. The connected school website and ERPNext do share data.

On this development machine, use **Start local ERPNext** if its status says stopped.
For initial setup on another computer, see [ERPNext instructions](erpnext/README.md).
Starting existing services preserves the permanent St. Carlos demo database.

## Accounts

All seeded demo accounts use password **`Sarathy@123`**. Administrative demo
verification code: **`246810`**.

| Role | Login |
| --- | --- |
| Native ERPNext / Platform Super Administrator | `platform@sarathy.demo` |
| School Administrator | `admin@stcarlos.demo` |
| Fleet Manager | `fleet@stcarlos.demo` |
| Driver | `ramesh@stcarlos.demo` |
| Attendant | `anitha@stcarlos.demo` |
| Parent / Guardian | `james@stcarlos.demo` |

The offline website has **Fill demo credentials**. Android's role selector fills
the seeded account. On native ERPNext, use its demo platform account, not the
separate internal `Administrator` account/password.

## A short demonstration

1. On Android, School Administrator publishes an announcement; sign out and open
   Parent to see it. Close/reopen the app to demonstrate retained changes.
2. Driver confirms presence for Route A; Attendant confirms separately; Driver
   starts it. Parent sees the journey and simulated map.
3. Driver ends the trip; Attendant independently confirms completion. Parent sees
   the completed journey. No real GPS or server is used in this offline build.
4. In the offline website, edit the school profile. Switch to Platform admin and
   inspect the same school; suspension/reactivation appears in an open school tab.
5. For the actual server demonstration, open native ERPNext and the connected
   school website. Changes use the permanent server dataset.

Reset offline records only through the app's explicit reset confirmation. Closing
the launcher or switching accounts does not reset data. Browser data belongs to
the `127.0.0.1:8765` origin; keep this address and browser profile for repeat demos.

## Refresh after development

The generated APK, websites and ZIP stay out of Git to avoid repository bloat.
They remain physically in this folder on this machine. Source scripts and build
metadata are tracked; a new clone needs a prepared bundle or these build steps.
The prepared bundle is also retained on the repository's
[GitHub Releases page](https://github.com/Altair-Q7/Transit-App/releases), separately
from expiring workflow artifacts. Extract its `demo/` folder into this repository
to restore the prepared APK and websites without building.

From `Frontend/mobile/`, build the explicitly offline APK:

```sh
flutter build apk --release --dart-define=SARATHY_OFFLINE_DEMO=true --build-name=1.3.0 --build-number=5
```

Then from the repository root:

```sh
python3 demo/prepare.py --apk Frontend/mobile/build/app/outputs/flutter-apk/app-release.apk
```

This builds both web variants, copies the APK and emits `SHA256SUMS` plus
`sarathy-demo-ready-1.3.0.zip`. It never resets a database. The ZIP contains the
prepared demo folder; actual ERPNext additionally needs this repository's Backend
source and Docker. See [verified scope](../Frontend/docs/offline-verification.md).

The APK is a release-mode demo with a development installation certificate.
