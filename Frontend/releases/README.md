# Android testing artifacts

Current connected build: **1.2.0 (4)**, package `in.sarathy.schooldemo`.

- `sarathy-connected-demo-1.2.0.apk`: Flutter release APK connected to the persistent Frappe + ERPNext demo.
- `connected-build-info.json`: build configuration and verified scope.
- `CONNECTED-SHA256SUMS`: checksum, rechecked on 5 December 2026.

SHA-256:

```text
bb4f72d45d62a1a1c70a57879498922f73b51a113b12c0b3c9d2ea26bb87004a
```

The APK uses `http://127.0.0.1:8001`. Start the backend and forward its port for a USB-connected Android device:

```bash
adb reverse tcp:8001 tcp:8001
adb install -r Frontend/releases/sarathy-connected-demo-1.2.0.apk
```

These commands run from the repository root. A deployed build needs the public HTTPS API address and controlled release signing. This artifact uses the local Android development key for installation tests; it is not a store release.

The 4 December A142 checks verified actual street-map rendering, real Driver GPS, two samples replayed after a 35-second outage, independent trip completion and foreground-service shutdown. They do not establish force-stop/reboot or long-shift background reliability. See [the dated verification record](../../Backend/docs/verification.md).

From `Frontend/mobile/`, rebuild with:

```bash
flutter build apk --release --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001
```

Copy `build/app/outputs/flutter-apk/app-release.apk` to the versioned release name, then update the connected metadata and checksum only after testing that build. APK outputs are ignored by Git.

The older `sarathy-frontend-demo-release.apk`, `build-info.json` and `SHA256SUMS` describe **1.1.0 (3)**, the local frontend-only preview. Keep their metadata separate from the connected build.
