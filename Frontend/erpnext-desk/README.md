# Sarathy Platform Super Administrator · ERPNext Desk

This is the authoritative frontend source for the customised native ERPNext Desk workspace. It follows the original React platform dashboard: yellow/charcoal, Poppins, sidebar navigation, cards, real maps and responsive tables. The React portal remains available as the original reference and School Administrator application.

- `src/page.js`: native Frappe page registration and asset loading.
- `src/platform.js`: MFA/session boundary, navigation, views, school actions, CSV export and MapLibre map.
- `src/platform.css`: scoped day/night theme and responsive layout. It does not restyle other ERPNext pages.

After editing, run from the repository root:

```bash
python Backend/scripts/sync-desk-assets.py
```

The generated deployment copies live inside the Frappe app's public/page directories. Keep those copies in sync so a backend image works without a separate Node service. The sync command uses the locked web MapLibre dependency when installed and preserves its licence; it can otherwise retain the packaged vendor assets.

Native route: `http://127.0.0.1:8001/desk/sarathy-platform`.

Sign in with `platform@sarathy.demo` / `Sarathy@123`, then verify with the demo code `246810`. Real platform users receive their own code through configured email. A dedicated Desk role grants this page only; it does not grant System Manager, accounting or raw school-DocType permissions. Server-side school scope still applies.

Backend endpoints and role provisioning are in `Backend/frappe-bench-app/sarathy/sarathy/services/platform_desk.py`. The native browser test is `Frontend/qa/frappe-desk.mjs`.
