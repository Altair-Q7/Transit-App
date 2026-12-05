/* Sarathy's native ERPNext Desk page. Server membership is the source of truth. */
(() => {
  "use strict";
  const API = "/api/method/sarathy.services.platform_desk.";
  const SESSION = "sarathy-desk-refresh-v1";
  const THEME = "sarathy-desk-theme";
  const paths = {
    dashboard:
      '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
    school: '<path d="m3 10 9-7 9 7v11H3zM9 21v-7h6v7M9 8h6M12 5v6"/>',
    users:
      '<circle cx="9" cy="8" r="3"/><path d="M3 21v-3a6 6 0 0 1 12 0v3M16 5a3 3 0 0 1 0 6M21 21v-3a6 6 0 0 0-4-5"/>',
    shield: '<path d="m12 3 8 3v6c0 5-8 9-8 9s-8-4-8-9V6zM8 12l3 3 5-6"/>',
    bus: '<rect x="4" y="3" width="16" height="16" rx="3"/><path d="M4 11h16M7 19v2m10-2v2M8 15h.01M16 15h.01M8 6h8"/>',
    chart: '<path d="M3 3v18h18M7 16v-5m5 5V7m5 9v-8"/>',
    file: '<path d="M14 2H5v20h14V7zM14 2v6h5M8 12h8m-8 4h6"/>',
    settings:
      '<path d="m9 3-1 3-3 1v3l-2 2 2 2v3l3 1 1 3h6l1-3 3-1v-3l2-2-2-2V7l-3-1-1-3z"/><circle cx="12" cy="12" r="3"/>',
    bell: '<path d="M6 8a6 6 0 0 1 12 0c0 8 3 8 3 10H3c0-2 3-2 3-10M10 22h4"/>',
    search: '<circle cx="10.5" cy="10.5" r="6.5"/><path d="m16 16 5 5"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    refresh: '<path d="M20 7a9 9 0 1 0 1 8M20 3v5h-5"/>',
    arrow: '<path d="M4 12h16m-6-6 6 6-6 6"/>',
    menu: '<path d="M4 6h16M4 12h16M4 18h16"/>',
    logout: '<path d="M9 3H3v18h6M9 12h12m-5-5 5 5-5 5"/>',
    pin: '<path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 0 1 16 0z"/><circle cx="12" cy="10" r="3"/>',
  };
  const nav = [
    ["Dashboard", "dashboard"],
    ["Schools", "school"],
    ["User Management", "users"],
    ["Approvals & Review", "shield"],
    ["Fleet Overview", "bus"],
    ["Platform Analytics", "chart"],
    ["Reports", "file"],
    ["Audit Logs", "shield"],
    ["Platform Settings", "settings"],
  ];
  const sub = {
    Dashboard: "Your school transportation platform, at a glance.",
    Schools: "Manage invitation-based onboarding and school access.",
    "User Management": "Account oversight across your authorised schools.",
    "Approvals & Review": "School onboarding and document review status.",
    "Fleet Overview": "Vehicle readiness and trip activity across schools.",
    "Platform Analytics":
      "Current platform totals from persisted school records.",
    Reports: "Export the records you are authorised to review.",
    "Audit Logs":
      "A traceable record of authenticated platform and school actions.",
    "Platform Settings": "Platform configuration and access boundaries.",
  };
  const esc = (value) =>
    String(value ?? "").replace(
      /[&<>"']/g,
      (c) =>
        ({
          "&": "&amp;",
          "<": "&lt;",
          ">": "&gt;",
          '"': "&quot;",
          "'": "&#39;",
        })[c],
    );
  const icon = (name) =>
    `<svg class="sp-icon" viewBox="0 0 24 24" aria-hidden="true">${paths[name] || paths.file}</svg>`;
  const human = (value) =>
    String(value ?? "")
      .replace(/([a-z])([A-Z])/g, "$1 $2")
      .replace(/^./, (c) => c.toUpperCase());
  const badge = (value) => {
    const label = human(value || "Not available");
    const green = /^(active|verified|operational|completed|approved)$/i.test(
      label,
    );
    const red = /suspend|reject|restrict|expired|cancel/i.test(label);
    return `<span class="sp-badge ${green ? "green" : red ? "red" : "amber"}">${esc(label)}</span>`;
  };
  const time = (value) =>
    value
      ? new Date(value).toLocaleString([], {
          day: "numeric",
          month: "short",
          hour: "2-digit",
          minute: "2-digit",
        })
      : "—";
  const key = () => crypto.randomUUID();

  class SarathyPlatformDesk {
    constructor(host, wrapper) {
      this.host = host;
      this.wrapper = wrapper;
      this.section = "Dashboard";
      this.search = "";
      this.filter = "All";
      this.data = null;
      this.token = null;
      this.error = "";
      this.notice = "";
      this.map = null;
      this.busMarkers = [];
      this.stopMarkers = [];
      this.theme = localStorage.getItem(THEME) || "system";
      this.media = matchMedia("(prefers-color-scheme: dark)");
      this.media.addEventListener("change", () => {
        if (this.theme === "system") this.applyTheme();
      });
      this.host.innerHTML =
        '<div class="sp-app"><div class="sp-workspace" style="margin:0;width:100%"><div class="sp-gate"><img src="/assets/sarathy/brand-mark.png" alt=""><h1>Sarathy</h1><p>Opening your secure platform workspace…</p></div></div></div>';
      this.root = this.host.querySelector(".sp-app");
      this.applyTheme();
      document.body.classList.add("sarathy-desk-active");
      frappe.router.on("change", () => {
        if (!frappe.get_route().includes("sarathy-platform"))
          document.body.classList.remove("sarathy-desk-active");
      });
      this.initialise();
    }
    show() {
      document.body.classList.add("sarathy-desk-active");
      this.map?.resize();
    }
    applyTheme() {
      this.dark =
        this.theme === "dark" ||
        (this.theme === "system" && this.media.matches);
      this.root.dataset.theme = this.dark ? "dark" : "light";
      if (this.map)
        this.map.setStyle(
          `/api/method/sarathy.api.map_style?theme=${this.dark ? "dark" : "light"}`,
        );
    }
    headers(auth = true) {
      return {
        "Content-Type": "application/json",
        "X-Frappe-CSRF-Token": frappe.csrf_token,
        ...(auth && this.token
          ? { Authorization: `Bearer ${this.token}` }
          : {}),
      };
    }
    async json(url, body, { auth = true, retry = true, method = "POST" } = {}) {
      const r = await fetch(url, {
        method,
        headers: this.headers(auth),
        credentials: "same-origin",
        ...(method === "GET" ? {} : { body: JSON.stringify(body || {}) }),
      });
      const raw = await r.json().catch(() => ({}));
      const value = raw.message ?? raw;
      if (r.status === 401 && auth && retry && this.refreshToken) {
        await this.refreshSession();
        return this.json(url, body, { auth, retry: false, method });
      }
      if (!r.ok)
        throw new Error(
          value.detail ||
            (r.status === 403
              ? "Your account cannot perform this action."
              : `Request failed (${r.status}).`),
        );
      return value;
    }
    async refreshSession() {
      const result = await this.json(
        "/api/method/sarathy.api.dispatch",
        {
          path: "/auth/refresh",
          method: "POST",
          body: { refreshToken: this.refreshToken },
        },
        { auth: false, retry: false },
      );
      this.accept(result);
    }
    accept(result) {
      if (
        result.user?.role !== "superAdmin" ||
        result.user?.email !== frappe.session.user
      )
        throw new Error(
          "Sign in with the same authorised platform administrator account.",
        );
      this.token = result.accessToken;
      this.refreshToken = result.refreshToken;
      sessionStorage.setItem(
        SESSION,
        JSON.stringify({
          refreshToken: this.refreshToken,
          email: result.user.email,
        }),
      );
    }
    async initialise() {
      try {
        const saved = JSON.parse(sessionStorage.getItem(SESSION) || "null");
        if (saved?.email === frappe.session.user) {
          this.refreshToken = saved.refreshToken;
          await this.refreshSession();
          await this.load();
          return;
        }
      } catch (_) {
        sessionStorage.removeItem(SESSION);
        this.token = null;
        this.refreshToken = null;
      }
      await this.challenge();
    }
    async challenge() {
      try {
        const { message: c } = await frappe.call({
          method: "sarathy.services.platform_desk.request_code",
          type: "POST",
        });
        this.root.innerHTML = `<main class="sp-workspace" style="margin:0;width:100%"><section class="sp-card sp-gate"><img src="/assets/sarathy/brand-mark.png" alt="Sarathy"><h1>Verify your access</h1><p>One more step before opening the Platform Super Administrator workspace.</p>${c.demoCode ? `<div class="sp-note">Permanent demo verification code: <strong>${esc(c.demoCode)}</strong></div>` : "<p>Enter the verification code sent to your registered email.</p>"}<form><label for="sp-otp">Verification code</label><input id="sp-otp" name="code" inputmode="numeric" pattern="[0-9]{6}" maxlength="6" autocomplete="one-time-code" required aria-label="Verification code"><div class="sp-dialog-error" role="alert"></div><button class="sp-button primary" type="submit">Verify & open workspace ${icon("arrow")}</button></form><p class="sp-subtitle" style="margin-top:18px!important">Your school scope and permissions are enforced by the server.</p></section></main>`;
        const form = this.root.querySelector("form");
        form.addEventListener("submit", async (e) => {
          e.preventDefault();
          const button = form.querySelector("button");
          button.disabled = true;
          form.querySelector("[role=alert]").textContent = "";
          try {
            const { message: result } = await frappe.call({
              method: "sarathy.services.platform_desk.verify_code",
              type: "POST",
              args: {
                challengeId: c.challengeId,
                code: form.elements.code.value,
              },
            });
            this.accept(result);
            await this.load();
          } catch (err) {
            form.querySelector("[role=alert]").textContent =
              err.message || "The code could not be verified.";
            button.disabled = false;
          }
        });
      } catch (err) {
        this.root.innerHTML = `<main class="sp-workspace" style="margin:0;width:100%"><section class="sp-card sp-gate"><h1>Access unavailable</h1><p>${esc(err.message || "Use an active Platform Super Administrator account.")}</p><button class="sp-button" data-logout>Sign out</button></section></main>`;
        this.root.querySelector("[data-logout]").onclick = () =>
          frappe.app.logout();
      }
    }
    async load() {
      this.data = await this.json(API + "data", null, { method: "GET" });
      this.error = "";
      this.render();
      if (!this.poll)
        this.poll = setInterval(async () => {
          if (
            document.hidden ||
            !document.body.classList.contains("sarathy-desk-active") ||
            this.busy ||
            this.root.querySelector("dialog[open]")
          )
            return;
          try {
            this.data = await this.json(API + "data", null, { method: "GET" });
            this.updateMapBuses();
            this.root.querySelectorAll("[data-updated]").forEach(
              (x) =>
                (x.textContent =
                  "Updated " +
                  new Date().toLocaleTimeString([], {
                    hour: "2-digit",
                    minute: "2-digit",
                  })),
            );
          } catch (err) {
            this.error = err.message;
            this.showError();
          }
        }, 15000);
    }
    async refresh() {
      try {
        this.busy = true;
        await this.load();
      } catch (err) {
        this.error = err.message;
        this.showError();
      } finally {
        this.busy = false;
      }
    }
    showError() {
      let box = this.root.querySelector("[data-error]");
      if (box) {
        box.textContent = this.error;
        box.hidden = !this.error;
      }
    }
    stats() {
      const d = this.data;
      return [
        {
          label: "Total schools",
          value: d.schools.length,
          sub:
            d.schools.filter((s) => s.status === "Active").length +
            " active organisations",
          icon: "school",
        },
        {
          label: "Registered users",
          value: d.users.length,
          sub: "Across authorised schools",
          icon: "users",
          tone: "blue",
        },
        {
          label: "Registered vehicles",
          value: d.vehicles.length,
          sub:
            d.vehicles.filter((v) => v.approved).length +
            " operationally approved",
          icon: "bus",
          tone: "green",
        },
        {
          label: "Pending onboarding",
          value: d.schools.filter(
            (s) => s.status !== "Active" && s.status !== "Suspended",
          ).length,
          sub: "School access and invitations",
          icon: "shield",
        },
      ];
    }
    render() {
      if (!this.data) return;
      if (this.map) {
        this.map.remove();
        this.map = null;
      }
      const d = this.data,
        u = d.user,
        initials = (u.name || u.email)
          .split(/\s+/)
          .slice(0, 2)
          .map((x) => x[0])
          .join("")
          .toUpperCase();
      this.root.innerHTML = `<button class="sp-scrim" aria-label="Close navigation"></button><aside class="sp-sidebar"><div class="sp-brand"><img src="/assets/sarathy/brand-mark.png" alt=""><div>Sarathy<small>PLATFORM WORKSPACE</small></div></div><div class="sp-nav-caption">WORKSPACE</div><nav class="sp-nav" aria-label="Platform navigation">${nav.map(([name, i]) => `<button data-nav="${esc(name)}" ${this.section === name ? 'aria-current="page"' : ""}>${icon(i)}<span>${esc(name)}</span></button>`).join("")}</nav><div class="sp-side-foot"><strong>${d.config.demoAccount ? "Permanent demo environment" : "Platform administration"}</strong>${d.config.demoAccount ? "St. Carlos data and history are retained." : "Only authorised school records are visible."}<button class="sp-button" style="margin-top:13px;width:100%" data-logout>${icon("logout")} Sign out</button></div></aside><div class="sp-workspace"><header class="sp-topbar"><button class="sp-icon-button sp-menu-toggle" aria-label="Open navigation">${icon("menu")}</button><div class="sp-breadcrumb"><span>Platform</span><span>›</span><strong>${esc(this.section)}</strong></div><div class="sp-top-actions"><select class="sp-theme" aria-label="Colour theme"><option value="system">System</option><option value="light">Light</option><option value="dark">Dark</option></select><button class="sp-icon-button" aria-label="Notifications" data-notifications>${icon("bell")}</button><div class="sp-account"><span class="sp-avatar">${esc(initials)}</span><div><strong>${esc(u.name)}</strong><small>Super Administrator</small></div></div></div></header><main class="sp-content"><div class="sp-title-row"><div><h1>${esc(this.section)}</h1><p class="sp-subtitle">${esc(sub[this.section])}</p></div><div class="sp-actions">${this.section === "Schools" ? `<button class="sp-button primary" data-invite>${icon("plus")} Invite school</button>` : ""}<button class="sp-button" data-refresh>${icon("refresh")} Refresh</button><span class="sp-live">Connected</span></div></div><div class="sp-error" data-error role="alert" ${this.error ? "" : "hidden"}>${esc(this.error)}</div>${this.notice ? `<div class="sp-success" role="status">${esc(this.notice)}</div>` : ""}<div data-section>${this.content()}</div><footer class="sp-footer"><span>Secure platform oversight · School approvals remain school-managed</span><span data-updated>Updated ${new Date().toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}</span></footer></main></div>`;
      this.root.querySelector(".sp-theme").value = this.theme;
      this.root.querySelector(".sp-theme").onchange = (e) => {
        this.theme = e.target.value;
        localStorage.setItem(THEME, this.theme);
        this.applyTheme();
      };
      this.root.querySelectorAll("[data-nav]").forEach(
        (b) =>
          (b.onclick = () => {
            this.section = b.dataset.nav;
            this.search = "";
            this.filter = "All";
            this.root.classList.remove("sp-menu-open");
            this.notice = "";
            this.render();
          }),
      );
      this.root.querySelector(".sp-menu-toggle").onclick = () =>
        this.root.classList.add("sp-menu-open");
      this.root.querySelector(".sp-scrim").onclick = () =>
        this.root.classList.remove("sp-menu-open");
      this.root.querySelector("[data-refresh]").onclick = () => this.refresh();
      this.root.querySelector("[data-logout]").onclick = () => this.logout();
      this.root.querySelector("[data-notifications]").onclick = () =>
        this.notifications();
      this.bindContent();
      this.applyTheme();
      if (this.root.querySelector("[data-map]")) this.renderMap();
    }
    filtered(items) {
      return items.filter(
        (x) =>
          (this.filter === "All" || x.status === this.filter) &&
          (!this.search ||
            Object.values(x)
              .filter((v) => typeof v === "string")
              .some((v) =>
                v.toLowerCase().includes(this.search.toLowerCase()),
              )),
      );
    }
    table(headers, rows, note = "") {
      return `<div class="sp-table-wrap"><table class="sp-table"><thead><tr>${headers.map((h) => `<th scope="col">${esc(h)}</th>`).join("")}</tr></thead><tbody>${rows.length ? rows.map((r) => `<tr>${r.map((c) => `<td>${c}</td>`).join("")}</tr>`).join("") : `<tr><td colspan="${headers.length}" class="sp-empty">No records match this view.</td></tr>`}</tbody></table></div>${note ? `<div class="sp-note">${esc(note)}</div>` : ""}`;
    }
    filterBar(statuses = []) {
      return `<div class="sp-filter-row"><label class="sp-search">${icon("search")}<input aria-label="Search records" placeholder="Search records…" value="${esc(this.search)}"></label>${statuses.length ? `<select aria-label="Filter status"><option>All</option>${statuses.map((s) => `<option ${this.filter === s ? "selected" : ""}>${esc(s)}</option>`).join("")}</select>` : ""}</div>`;
    }
    schoolName(id) {
      return this.data.schools.find((s) => s.id === id)?.name || id || "—";
    }
    statusBars(rows, field = "status") {
      const counts = {};
      for (const row of rows) {
        const value = human(row[field] || "Not submitted");
        counts[value] = (counts[value] || 0) + 1;
      }
      return `<div class="sp-bars">${
        Object.entries(counts)
          .map(
            ([name, count]) =>
              `<div class="sp-bar"><div><span>${esc(name)}</span><strong>${count}</strong></div><div class="sp-bar-track"><i style="width:${(count / Math.max(1, rows.length)) * 100}%"></i></div></div>`,
          )
          .join("") || '<p class="sp-empty">No records yet.</p>'
      }</div>`;
    }
    activity() {
      return `<div>${
        this.data.audit
          .slice()
          .sort((a, b) => String(b.time).localeCompare(String(a.time)))
          .slice(0, 6)
          .map(
            (a) =>
              `<div class="sp-list-item">${icon("shield")}<div><strong>${esc(human(a.action))}</strong><small>${esc(a.actor || "System")} · ${esc(a.schoolName || this.schoolName(a.schoolId))}</small></div><time>${esc(time(a.time))}</time></div>`,
          )
          .join("") ||
        '<p class="sp-empty">Audit activity will appear here.</p>'
      }</div>`;
    }
    content() {
      const d = this.data;
      if (this.section === "Dashboard")
        return `<div class="sp-stat-grid">${this.stats()
          .map(
            (s) =>
              `<article class="sp-stat"><div><span>${esc(s.label)}</span><strong>${s.value}</strong><small>${esc(s.sub)}</small></div><i class="sp-stat-icon ${s.tone || ""}">${icon(s.icon)}</i></article>`,
          )
          .join(
            "",
          )}</div><div class="sp-dashboard-grid"><section class="sp-card"><div class="sp-card-head"><div><h2>Fleet activity</h2><p>Real street maps and authorised school routes</p></div><span class="sp-live">${d.trips.filter((t) => ["active", "interrupted", "completionPending"].includes(t.status)).length} active trips</span></div><div class="sp-map" data-map aria-label="Fleet street map"></div><div class="sp-map-caption"><span>● Route stops</span><span>Dashed lines connect stops</span><span>GPS markers require received locations</span></div></section><section class="sp-card"><div class="sp-card-head"><div><h2>School access</h2><p>Current onboarding and organisation status</p></div></div>${this.statusBars(d.schools)}<div class="sp-note">Demo accounts remain isolated from real schools.</div></section></div><div class="sp-columns"><section class="sp-card"><div class="sp-card-head"><h2>Recent activity</h2></div>${this.activity()}</section><section class="sp-card"><div class="sp-card-head"><div><h2>Trip overview</h2><p>Persisted operational records</p></div><strong class="sp-chart-count">${d.trips.length}</strong></div>${this.statusBars(d.trips)}</section></div>`;
      if (this.section === "Schools")
        return `<section class="sp-card">${this.filterBar(["Active", "Invited", "Onboarding Complete", "Suspended"])}${this.table(
          [
            "School organisation",
            "School ID",
            "Primary contact",
            "Location",
            "Status",
            "Actions",
          ],
          this.filtered(d.schools).map((s) => [
            `<strong>${esc(s.name)}</strong>${s.isDemo ? "<small>Permanent demo school</small>" : ""}`,
            esc(s.id),
            `<strong>${esc(s.contact || "Awaiting contact")}</strong><small>${esc(s.email)}</small>`,
            esc(s.city || "—"),
            badge(s.status),
            `<div class="sp-actions"><button class="sp-button" data-detail="school" data-id="${esc(s.id)}">View</button>${s.status === "Invited" && s.isDemo ? `<button class="sp-button" data-action="onboarding" data-id="${esc(s.id)}">Demo onboarding</button>` : ""}${s.status === "Onboarding Complete" ? `<button class="sp-button" data-action="activate" data-id="${esc(s.id)}">Activate</button>` : ""}${["Active", "Suspended"].includes(s.status) ? `<button class="sp-button ${s.status === "Active" ? "danger" : ""}" data-action="${s.status === "Active" ? "suspend" : "reactivate"}" data-id="${esc(s.id)}">${s.status === "Active" ? "Suspend" : "Reactivate"}</button>` : ""}</div>`,
          ]),
        )}</section>`;
      if (this.section === "User Management")
        return `<section class="sp-card">${this.filterBar(["Verified", "Suspended", "Submitted", "Not Submitted"])}${this.table(
          ["User", "Role", "School", "Account status"],
          this.filtered(d.users).map((u) => [
            `<strong>${esc(u.name)}</strong><small>${esc(u.email)}</small>`,
            esc(human(u.role)),
            esc(u.schoolName || this.schoolName(u.schoolId)),
            badge(u.status || "Active"),
          ]),
          "School administrators manage routine staff verification. Platform access provides oversight and audit.",
        )}</section>`;
      if (this.section === "Approvals & Review")
        return `<section class="sp-card"><div class="sp-card-head"><div><h2>School onboarding</h2><p>School access awaiting platform action</p></div></div>${this.table(
          ["School", "Status", "Contact"],
          d.schools
            .filter((s) =>
              ["Invited", "Onboarding Complete"].includes(s.status),
            )
            .map((s) => [esc(s.name), badge(s.status), esc(s.email)]),
        )}</section><section class="sp-card"><div class="sp-card-head"><div><h2>Vehicle document oversight</h2><p>Uploaded, verified and expired certificate records</p></div></div>${this.filterBar(["Uploaded", "Verified", "Rejected", "Expired", "Superseded"])}${this.table(
          ["Document", "School", "Vehicle", "Expiry", "Review status"],
          this.filtered(d.documents).map((x) => [
            `<strong>${esc(x.name || x.type)}</strong><small>${esc(x.number || "—")}</small>`,
            esc(x.schoolName || this.schoolName(x.schoolId)),
            esc(x.vehicleId),
            esc(x.expiry || "—"),
            badge(x.status),
          ]),
          "Routine document verification and final vehicle approval remain school-managed.",
        )}</section>`;
      if (this.section === "Fleet Overview")
        return `<section class="sp-card">${this.filterBar(["Operational", "Under Review", "Draft", "Restricted", "Maintenance"])}${this.table(
          ["Vehicle", "School", "Model", "Capacity", "Status"],
          this.filtered(d.vehicles).map((v) => [
            `<strong>${esc(v.registration)}</strong><small>${esc(v.name || v.id)}</small>`,
            esc(v.schoolName || this.schoolName(v.schoolId)),
            esc(v.model || "—"),
            esc(v.capacity || v.seats || "—"),
            badge(v.status),
          ]),
        )}</section><section class="sp-card"><div class="sp-card-head"><h2>Trip activity</h2></div>${this.table(
          ["Trip", "School", "Departure", "Status", "Crew completion"],
          d.trips.map((t) => [
            `<strong>${esc(t.title)}</strong><small>${esc(t.id)}</small>`,
            esc(t.schoolName || this.schoolName(t.schoolId)),
            esc(time(t.startTime)),
            badge(t.status),
            `${t.driverCompletion ? "Driver ✓" : "Driver pending"} · ${t.attendantCompletion ? "Attendant ✓" : "Attendant pending"}`,
          ]),
        )}</section>`;
      if (this.section === "Platform Analytics")
        return `<div class="sp-stat-grid">${this.stats()
          .map(
            (s) =>
              `<article class="sp-stat"><div><span>${esc(s.label)}</span><strong>${s.value}</strong><small>${esc(s.sub)}</small></div><i class="sp-stat-icon">${icon(s.icon)}</i></article>`,
          )
          .join(
            "",
          )}</div><div class="sp-columns"><section class="sp-card"><div class="sp-card-head"><h2>School status</h2></div>${this.statusBars(d.schools)}</section><section class="sp-card"><div class="sp-card-head"><h2>Vehicle readiness</h2></div>${this.statusBars(d.vehicles)}</section><section class="sp-card"><div class="sp-card-head"><h2>Trip lifecycle</h2></div>${this.statusBars(d.trips)}</section><section class="sp-card"><div class="sp-card-head"><h2>User roles</h2></div>${this.statusBars(d.users, "role")}</section></div><div class="sp-note">Counts reflect stored records. No historical trends or traffic predictions are invented.</div>`;
      if (this.section === "Reports")
        return `<div class="sp-columns">${[
          [
            "schools",
            "School organisations",
            "School access and onboarding records",
            "school",
          ],
          [
            "users",
            "User directory",
            "Role and school membership overview",
            "users",
          ],
          [
            "vehicles",
            "Fleet register",
            "Vehicle readiness and registration details",
            "bus",
          ],
          [
            "trips",
            "Trip history",
            "Trip lifecycle and crew confirmations",
            "pin",
          ],
          [
            "documents",
            "Document register",
            "Certificate status and expiry dates",
            "file",
          ],
          [
            "audit",
            "Audit history",
            "Authenticated actions and reasons",
            "shield",
          ],
        ]
          .map(
            ([id, title, description, i]) =>
              `<section class="sp-card"><div class="sp-card-head"><div><h2>${icon(i)} ${esc(title)}</h2><p>${esc(description)}</p></div><button class="sp-button" data-export="${id}">Export CSV</button></div><div class="sp-note">${d[id].length} authorised records</div></section>`,
          )
          .join("")}</div>`;
      if (this.section === "Audit Logs")
        return `<section class="sp-card">${this.filterBar()}${this.table(
          ["Time", "Actor", "School", "Action", "Detail"],
          this.filtered(d.audit)
            .slice()
            .sort((a, b) => String(b.time).localeCompare(String(a.time)))
            .map((a) => [
              esc(time(a.time)),
              esc(a.actor || "System"),
              esc(a.schoolName || this.schoolName(a.schoolId)),
              `<strong>${esc(human(a.action))}</strong>`,
              `<span style="white-space:normal;display:block;max-width:460px">${esc(a.detail || "—")}</span>`,
            ]),
          "Audit records are read-only and retain the actual authenticated actor.",
        )}</section>`;
      const c = d.config || {};
      return `<div class="sp-columns"><section class="sp-card"><div class="sp-card-head"><h2>Platform environment</h2></div>${[
        ["Application", "Sarathy"],
        ["Platform interface", "Custom ERPNext Desk workspace"],
        [
          "Data scope",
          d.config.demoAccount
            ? "Demo schools only"
            : "Authorised platform schools",
        ],
        ["Authentication", "Password + verification code"],
        ["Public registration", "Disabled"],
      ]
        .map(
          ([a, b]) =>
            `<div class="sp-kv"><small>${esc(a)}</small><strong>${esc(b)}</strong></div>`,
        )
        .join(
          "",
        )}</section><section class="sp-card"><div class="sp-card-head"><h2>Maps and location</h2></div>${[
        ["Map renderer", "MapLibre"],
        ["Street data", "OpenStreetMap · OpenFreeMap"],
        [
          "Address search & directions",
          c.geoapifyConfigured
            ? "Geoapify configured"
            : "Provider key required",
        ],
        ["GPS update interval", (c.locationUpdateSeconds || 10) + " seconds"],
        ["GPS collection", "Assigned Driver during an active trip"],
      ]
        .map(
          ([a, b]) =>
            `<div class="sp-kv"><small>${esc(a)}</small><strong>${esc(b)}</strong></div>`,
        )
        .join(
          "",
        )}</section><section class="sp-card"><div class="sp-card-head"><h2>Safeguards</h2></div><div class="sp-note">School isolation, verified crew, document eligibility and independent completion checks are enforced on the server. Platform users cannot impersonate crew or silently approve school records.</div><div class="sp-kv"><small>Demo database</small><strong>Persistent</strong></div><div class="sp-kv"><small>Routine staff review</small><strong>School Administrator</strong></div><div class="sp-kv"><small>Backend configuration</small><strong>Managed on the server</strong></div></section></div>`;
    }
    bindContent() {
      const input = this.root.querySelector(".sp-search input");
      if (input)
        input.oninput = (e) => {
          const pos = e.target.selectionStart;
          this.search = e.target.value;
          this.rebuildSection();
          const next = this.root.querySelector(".sp-search input");
          next?.focus();
          next?.setSelectionRange(pos, pos);
        };
      const filter = this.root.querySelector(".sp-filter-row select");
      if (filter)
        filter.onchange = (e) => {
          this.filter = e.target.value;
          this.rebuildSection();
        };
      this.root
        .querySelectorAll("[data-action]")
        .forEach(
          (b) =>
            (b.onclick = () =>
              this.schoolAction(b.dataset.action, b.dataset.id)),
        );
      this.root
        .querySelectorAll("[data-detail]")
        .forEach(
          (b) =>
            (b.onclick = () => this.details(b.dataset.detail, b.dataset.id)),
        );
      this.root
        .querySelectorAll("[data-export]")
        .forEach((b) => (b.onclick = () => this.exportCSV(b.dataset.export)));
      const invite = this.root.querySelector("[data-invite]");
      if (invite) invite.onclick = () => this.invite();
    }
    rebuildSection() {
      this.root.querySelector("[data-section]").innerHTML = this.content();
      this.bindContent();
    }
    dialog(title, body, submitLabel, onSubmit) {
      const dialog = document.createElement("dialog");
      dialog.className = "sp-dialog";
      dialog.setAttribute("aria-label", title);
      dialog.innerHTML = `<form><div class="sp-dialog-head"><h2>${esc(title)}</h2></div><div class="sp-dialog-body">${body}<div class="sp-dialog-error" role="alert"></div></div><div class="sp-dialog-foot"><button type="button" class="sp-button" data-close>${onSubmit ? "Cancel" : "Close"}</button>${onSubmit ? `<button type="submit" class="sp-button primary">${esc(submitLabel)}</button>` : ""}</div></form>`;
      this.root.append(dialog);
      dialog.querySelector("[data-close]").onclick = () => dialog.close();
      dialog.addEventListener("close", () => dialog.remove(), { once: true });
      if (onSubmit) {
        const requestId = key();
        dialog.querySelector("form").onsubmit = async (e) => {
          e.preventDefault();
          const submit = dialog.querySelector("[type=submit]");
          submit.disabled = true;
          const error = dialog.querySelector("[role=alert]");
          error.textContent = "";
          try {
            await onSubmit(new FormData(e.target), requestId);
            dialog.close();
          } catch (err) {
            error.textContent =
              err.message || "The server has not confirmed this change.";
            submit.disabled = false;
          }
        };
      }
      dialog.showModal();
      return dialog;
    }
    async command(name, payload, idempotencyKey) {
      this.busy = true;
      try {
        const result = await this.json(API + "action", {
          name,
          payload,
          idempotencyKey: idempotencyKey || key(),
        });
        if (result.data) this.data = result.data;
        else this.data = await this.json(API + "data", null, { method: "GET" });
        this.error = "";
        this.notice = "The server saved this change.";
        if (result.result?.invitation?.code)
          this.notice = `School invitation created. Demo reference: ${result.result.invitation.code}. Expires ${time(result.result.invitation.expiresAt)}.`;
        this.render();
        return result;
      } finally {
        this.busy = false;
      }
    }
    field(
      name,
      label,
      { type = "text", required = true, placeholder = "" } = {},
    ) {
      return `<label class="sp-field"><span>${esc(label)}</span><input name="${esc(name)}" type="${esc(type)}" ${required ? "required" : ""} maxlength="254" placeholder="${esc(placeholder)}"></label>`;
    }
    invite() {
      this.dialog(
        "Invite a school",
        this.field("name", "School name") +
          this.field("city", "City / region") +
          this.field("contact", "Primary administrator name") +
          this.field("email", "Administrator email", { type: "email" }) +
          '<div class="sp-note">The invited administrator verifies their contact and completes onboarding before platform activation. Demo invitations remain in the demo environment.</div>',
        "Send invitation",
        async (form, id) => {
          await this.command("school.invite", Object.fromEntries(form), id);
        },
      );
    }
    schoolAction(action, id) {
      const s = this.data.schools.find((s) => s.id === id);
      if (!s) return;
      const names = {
        onboarding: "Complete demo onboarding",
        activate: "Activate school",
        suspend: "Suspend school",
        reactivate: "Reactivate school",
      };
      const reason = ["suspend", "reactivate"].includes(action);
      const body = `<p>${esc(s.name)}</p><div class="sp-note">${action === "onboarding" ? "This explicit simulation is available for fictional demo schools only. Real schools complete onboarding through their invited administrator." : action === "suspend" ? "This blocks school operations while retaining its database records and audit history." : "The server will validate school scope and onboarding before applying this action."}</div>${reason ? '<label class="sp-field" style="margin-top:18px"><span>Reason</span><textarea name="reason" required maxlength="1000"></textarea></label>' : ""}`;
      this.dialog(
        names[action],
        body,
        names[action],
        async (form, requestId) => {
          const name =
            action === "reactivate" ? "school.suspend" : "school." + action;
          await this.command(
            name,
            {
              id,
              ...(reason
                ? {
                    reason: form.get("reason"),
                    active: action === "reactivate",
                  }
                : {}),
            },
            requestId,
          );
        },
      );
    }
    details(type, id) {
      const row =
        type === "school" ? this.data.schools.find((x) => x.id === id) : null;
      if (!row) return;
      this.dialog(
        row.name,
        `<dl class="sp-detail-list">${Object.entries(row)
          .filter(([, v]) => ["string", "number", "boolean"].includes(typeof v))
          .map(
            ([k, v]) =>
              `<dt>${esc(human(k))}</dt><dd>${esc(typeof v === "boolean" ? (v ? "Yes" : "No") : v)}</dd>`,
          )
          .join("")}</dl>`,
      );
    }
    notifications() {
      const items = this.data.notifications || [];
      this.dialog(
        "Notifications",
        items.length
          ? items
              .slice(0, 20)
              .map(
                (n) =>
                  `<div class="sp-list-item"><div><strong>${esc(n.title)}</strong><small>${esc(n.message)}</small><small>${esc(time(n.time))}</small></div></div>`,
              )
              .join("")
          : '<p class="sp-empty">No notifications.</p>',
      );
    }
    exportCSV(collection) {
      const records = this.data[collection] || [];
      const fields = [
        ...new Set(
          records.flatMap((r) =>
            Object.keys(r).filter((k) => !r[k] || typeof r[k] !== "object"),
          ),
        ),
      ];
      const cell = (value) => {
        let text = String(value ?? "");
        if (/^[=+@\-\t\r]/.test(text)) text = "'" + text;
        return '"' + text.replace(/"/g, '""') + '"';
      };
      const csv =
        "\ufeff" +
        [fields, ...records.map((r) => fields.map((k) => r[k]))]
          .map((row) => row.map(cell).join(","))
          .join("\r\n");
      const url = URL.createObjectURL(
        new Blob([csv], { type: "text/csv;charset=utf-8" }),
      );
      const a = document.createElement("a");
      a.href = url;
      a.download =
        "sarathy-" +
        collection +
        "-" +
        new Date().toISOString().slice(0, 10) +
        ".csv";
      a.click();
      setTimeout(() => URL.revokeObjectURL(url), 1000);
    }
    async renderMap() {
      const container = this.root.querySelector("[data-map]");
      if (!container) return;
      try {
        const ml = await import("/assets/sarathy/vendor/maplibre-gl.js");
        if (!container.isConnected) return;
        this.map = new ml.Map({
          container,
          style: `/api/method/sarathy.api.map_style?theme=${this.dark ? "dark" : "light"}`,
          center: [76.34, 10.025],
          zoom: 11,
          attributionControl: true,
        });
        this.ml = ml;
        this.map.addControl(
          new ml.NavigationControl({ showCompass: false }),
          "top-right",
        );
        this.map.on("error", (event) => {
          if (!container.querySelector("[data-map-error]")) {
            const x = document.createElement("div");
            x.dataset.mapError = "";
            x.className = "sp-note";
            x.style.cssText =
              "position:absolute;bottom:30px;left:12px;max-width:90%;z-index:2";
            x.textContent =
              "Street map resources are temporarily unavailable. School records remain available.";
            container.append(x);
          }
        });
        this.map.on("style.load", () => this.mapRoutes());
        const points = (this.data.routes || [])
          .flatMap((r) => (r.stops || []).map((s) => [s.longitude, s.latitude]))
          .filter((p) => p.every(Number.isFinite));
        if (points.length) {
          const bounds = new ml.LngLatBounds();
          for (const p of points) bounds.extend(p);
          this.map.fitBounds(bounds, {
            padding: 40,
            maxZoom: 13,
            animate: false,
          });
        }
        this.map.once("load", () => this.updateMapBuses());
      } catch (err) {
        container.innerHTML =
          '<div class="sp-empty">The street map could not be loaded. Refresh to retry.</div>';
      }
    }
    mapRoutes() {
      if (!this.map) return;
      for (const marker of this.stopMarkers) marker.remove();
      this.stopMarkers = [];
      const features = [];
      let index = 0;
      for (const route of this.data.routes || []) {
        const stops = (route.stops || []).filter(
          (s) => Number.isFinite(s.latitude) && Number.isFinite(s.longitude),
        );
        if (stops.length >= 2)
          features.push({
            type: "Feature",
            properties: { road: !!route.geometry },
            geometry: route.geometry || {
              type: "LineString",
              coordinates: stops.map((s) => [s.longitude, s.latitude]),
            },
          });
        for (const stop of stops) {
          const el = document.createElement("div");
          el.className = "sp-stop";
          el.textContent = String(++index);
          el.title = stop.name;
          this.stopMarkers.push(
            new this.ml.Marker({ element: el })
              .setLngLat([stop.longitude, stop.latitude])
              .setPopup(
                new this.ml.Popup({ offset: 12 }).setText(
                  route.name + " · " + stop.name,
                ),
              )
              .addTo(this.map),
          );
        }
      }
      if (!this.map.getSource("sarathy-routes"))
        this.map.addSource("sarathy-routes", {
          type: "geojson",
          data: { type: "FeatureCollection", features },
        });
      if (!this.map.getLayer("sarathy-route-lines"))
        this.map.addLayer({
          id: "sarathy-route-lines",
          type: "line",
          source: "sarathy-routes",
          paint: {
            "line-color": "#d8ad27",
            "line-width": 3,
            "line-opacity": 0.8,
            "line-dasharray": [3, 2],
          },
        });
    }
    updateMapBuses() {
      if (!this.map || !this.ml) return;
      for (const m of this.busMarkers) m.remove();
      this.busMarkers = [];
      for (const point of this.data.tracking || []) {
        if (
          !Number.isFinite(point.latitude) ||
          !Number.isFinite(point.longitude)
        )
          continue;
        const el = document.createElement("div");
        el.className = "sp-bus" + (point.stale ? " sp-stale" : "");
        el.innerHTML = icon("bus");
        const age = point.capturedAt
          ? Math.max(
              0,
              Math.round((Date.now() - Date.parse(point.capturedAt)) / 1000),
            )
          : null;
        el.title = `${point.tripId} · ${point.source === "demo" ? "Simulation" : point.stale ? "Last known GPS" : "Live GPS"} · ${age === null ? "time unavailable" : age + " seconds ago"}`;
        this.busMarkers.push(
          new this.ml.Marker({ element: el })
            .setLngLat([point.longitude, point.latitude])
            .setPopup(new this.ml.Popup({ offset: 16 }).setText(el.title))
            .addTo(this.map),
        );
      }
    }
    async logout() {
      try {
        if (this.token)
          await this.json(
            "/api/method/sarathy.api.dispatch",
            {
              path: "/auth/logout",
              method: "POST",
              body: { refreshToken: this.refreshToken },
            },
            { retry: false },
          );
      } catch (_) {
        /* Native logout still ends the Desk browser session. */
      }
      sessionStorage.removeItem(SESSION);
      this.token = this.refreshToken = null;
      clearInterval(this.poll);
      frappe.app.logout();
    }
  }
  window.SarathyPlatformDesk = SarathyPlatformDesk;
})();
