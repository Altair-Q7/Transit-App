"""Build the editable application blueprint. Run from any working directory.

Dependencies: python-docx and Graphviz. Render and inspect the resulting Word
document after changing content; generating a file is not visual verification.
"""

from pathlib import Path
import subprocess

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Inches, Pt, RGBColor
from docx.opc.constants import RELATIONSHIP_TYPE as RT


HERE = Path(__file__).resolve().parent
OUTPUT = HERE / "Sarathy-Application-Blueprint.docx"
for stem in ("architecture", "trip-lifecycle"):
    subprocess.run(["dot", "-Tpng", "-Gdpi=180", str(HERE / f"{stem}.dot"), "-o", str(HERE / f"{stem}.png")], check=True)
doc = Document()
section = doc.sections[0]
section.page_width, section.page_height = Inches(8.5), Inches(11)
section.top_margin = section.bottom_margin = Inches(1)
section.left_margin = section.right_margin = Inches(1)
section.header_distance = section.footer_distance = Inches(0.45)

for name in ["Normal", "Title", "Subtitle", "Heading 1", "Heading 2", "Heading 3", "Caption", "List Bullet", "List Number"]:
    style = doc.styles[name]
    style.font.name = "Times New Roman"
    style.font.color.rgb = RGBColor(0, 0, 0)
    style.font.size = Pt(12)
    rpr = style.element.get_or_add_rPr()
    fonts = rpr.find(qn("w:rFonts"))
    if fonts is not None:
        for attr in list(fonts.attrib):
            if "Theme" in attr:
                del fonts.attrib[attr]
        for attr in ("ascii", "hAnsi", "eastAsia", "cs"):
            fonts.set(qn("w:" + attr), "Times New Roman")
    pf = style.paragraph_format
    pf.space_before, pf.space_after, pf.line_spacing = Pt(0), Pt(6), 1.1
doc.styles["Title"].font.size = Pt(19)
doc.styles["Title"].font.bold = True
doc.styles["Subtitle"].font.size = Pt(12)
for name, size in [("Heading 1", 15), ("Heading 2", 13), ("Heading 3", 12)]:
    doc.styles[name].font.size = Pt(size)
    doc.styles[name].font.bold = True
    doc.styles[name].paragraph_format.space_before = Pt(12)
    doc.styles[name].paragraph_format.keep_with_next = True
doc.styles["Caption"].font.size = Pt(10)
doc.styles["Caption"].font.italic = True
doc.styles["Caption"].font.bold = False
for border in doc.styles["Title"].element.xpath("./w:pPr/w:pBdr/w:bottom"):
    border.set(qn("w:val"), "nil")
doc.core_properties.title = "Sarathy Application Blueprint"
doc.core_properties.subject = "Architecture, implementation procedures, verification and completion plan"
doc.core_properties.author = "Sarathy development"
doc.core_properties.keywords = "Sarathy, Flutter, React, Frappe, ERPNext, blueprint"

header = section.header.paragraphs[0]
header.alignment = WD_ALIGN_PARAGRAPH.RIGHT
run = header.add_run("SARATHY  /  APPLICATION BLUEPRINT")
run.font.name, run.font.size = "Times New Roman", Pt(9)
footer = section.footer.paragraphs[0]
footer.alignment = WD_ALIGN_PARAGRAPH.CENTER
run = footer.add_run()
field = OxmlElement("w:fldSimple")
field.set(qn("w:instr"), "PAGE")
run._r.addnext(field)

bookmark_id = 0


def p(text, style=None):
    return doc.add_paragraph(text, style)


def link(paragraph, label, target=None, anchor=None):
    node = OxmlElement("w:hyperlink")
    if anchor:
        node.set(qn("w:anchor"), anchor)
    else:
        node.set(qn("r:id"), paragraph.part.relate_to(target, RT.HYPERLINK, is_external=True))
    run = OxmlElement("w:r")
    rpr = OxmlElement("w:rPr")
    fonts = OxmlElement("w:rFonts")
    fonts.set(qn("w:ascii"), "Times New Roman")
    fonts.set(qn("w:hAnsi"), "Times New Roman")
    rpr.append(fonts)
    run.append(rpr)
    text = OxmlElement("w:t")
    text.text = label
    run.append(text)
    node.append(run)
    paragraph._p.append(node)


def heading(text, level=1, anchor=None):
    global bookmark_id
    paragraph = doc.add_heading(text, level)
    if anchor:
        bookmark_id += 1
        start, end = OxmlElement("w:bookmarkStart"), OxmlElement("w:bookmarkEnd")
        start.set(qn("w:id"), str(bookmark_id))
        start.set(qn("w:name"), anchor)
        end.set(qn("w:id"), str(bookmark_id))
        paragraph._p.insert(0, start)
        paragraph._p.append(end)
    return paragraph


def bullets(items, numbered=False):
    number_id = None
    if numbered:
        numbering = doc.part.numbering_part.element
        base_id = doc.styles["List Number"].element.xpath("./w:pPr/w:numPr/w:numId")[0].get(qn("w:val"))
        base = numbering.xpath(f'./w:num[@w:numId="{base_id}"]')[0]
        abstract_id = base.find(qn("w:abstractNumId")).get(qn("w:val"))
        number_id = max(int(node.get(qn("w:numId"))) for node in numbering.xpath("./w:num")) + 1
        num = OxmlElement("w:num")
        num.set(qn("w:numId"), str(number_id))
        abstract = OxmlElement("w:abstractNumId")
        abstract.set(qn("w:val"), abstract_id)
        num.append(abstract)
        override = OxmlElement("w:lvlOverride")
        override.set(qn("w:ilvl"), "0")
        start = OxmlElement("w:startOverride")
        start.set(qn("w:val"), "1")
        override.append(start)
        num.append(override)
        numbering.append(num)
    for text in items:
        paragraph = p(text, "List Number" if numbered else "List Bullet")
        if number_id is not None:
            props = paragraph._p.get_or_add_pPr()
            numbers = OxmlElement("w:numPr")
            level = OxmlElement("w:ilvl")
            level.set(qn("w:val"), "0")
            value = OxmlElement("w:numId")
            value.set(qn("w:val"), str(number_id))
            numbers.extend([level, value])
            props.append(numbers)


def table(headers, rows, widths):
    result = doc.add_table(rows=1, cols=len(headers))
    result.alignment = WD_TABLE_ALIGNMENT.CENTER
    result.autofit = False
    for col, width in zip(result.columns, widths):
        col.width = Inches(width)
    for cell, text, width in zip(result.rows[0].cells, headers, widths):
        cell.width = Inches(width)
        cell.text = text
        shade = OxmlElement("w:shd")
        shade.set(qn("w:fill"), "EBEDF0")
        cell._tc.get_or_add_tcPr().append(shade)
    repeat = OxmlElement("w:tblHeader")
    result.rows[0]._tr.get_or_add_trPr().append(repeat)
    for row in rows:
        cells = result.add_row().cells
        for cell, text, width in zip(cells, row, widths):
            cell.width = Inches(width)
            cell.text = text
    for row_index, row in enumerate(result.rows):
        cannot_split = OxmlElement("w:cantSplit")
        row._tr.get_or_add_trPr().append(cannot_split)
        for cell in row.cells:
            cell.vertical_alignment = WD_CELL_VERTICAL_ALIGNMENT.TOP
            props = cell._tc.get_or_add_tcPr()
            margins = OxmlElement("w:tcMar")
            for side, size in [("top", 65), ("bottom", 65), ("left", 90), ("right", 90)]:
                node = OxmlElement("w:" + side)
                node.set(qn("w:w"), str(size))
                node.set(qn("w:type"), "dxa")
                margins.append(node)
            props.append(margins)
            for para in cell.paragraphs:
                para.paragraph_format.space_after = Pt(3)
                para.paragraph_format.line_spacing = 1.0
                if row_index == 0:
                    para.paragraph_format.keep_with_next = True
                for run in para.runs:
                    run.font.size = Pt(11)
                    run.bold = row_index == 0
    borders = OxmlElement("w:tblBorders")
    for name in ("top", "left", "bottom", "right", "insideH", "insideV"):
        edge = OxmlElement("w:" + name)
        edge.set(qn("w:val"), "single")
        edge.set(qn("w:sz"), "4")
        edge.set(qn("w:color"), "D9D9D9")
        borders.append(edge)
    result._tbl.tblPr.append(borders)
    p("").paragraph_format.space_after = Pt(0)
    return result


def image(filename, caption, width=6.2):
    paragraph = p("")
    paragraph.alignment = WD_ALIGN_PARAGRAPH.CENTER
    paragraph.paragraph_format.keep_with_next = True
    paragraph.add_run().add_picture(str(HERE / filename), width=Inches(width))
    p(caption, "Caption")


def code(text):
    paragraph = p(text)
    paragraph.paragraph_format.left_indent = Inches(0.15)
    paragraph.paragraph_format.keep_together = True
    for run in paragraph.runs:
        run.font.size = Pt(10)
    return paragraph


chapters = [
    ("purpose", "1. Purpose, scope and readiness"),
    ("procedure", "2. Procedures used to build the application"),
    ("roles", "3. People, applications and authority"),
    ("architecture", "4. Platform architecture and code structure"),
    ("records", "5. Data model and permanent demonstration school"),
    ("identity", "6. Authentication, APIs and school isolation"),
    ("trips", "7. Operational workflows and trip lifecycle"),
    ("tracking", "8. GPS, maps and location reliability"),
    ("interface", "9. Interface and native ERPNext administration"),
    ("runbook", "10. Development and deployment procedures"),
    ("evidence", "11. Verification record and its limits"),
    ("completion", "12. Remaining work and completion gates"),
    ("learning", "13. Learning guide and source map"),
]

p("Sarathy Application Blueprint", "Title")
p("Architecture, build procedures and completion plan", "Subtitle")
p("Prepared 5 December 2026. Working baseline: the local Frappe + ERPNext implementation and retained verification evidence from 4 December 2026.")
p("Sarathy is a school transportation and fleet management platform. One backend serves the Android application, the school web portal and the native ERPNext platform workspace. The St. Carlos demonstration school remains a persistent fictional institution throughout development and future operation.")
p("The application already supports connected accounts, school-scoped records, fleet and trip workflows, private vehicle documents, real street maps and an Android GPS workflow. It is ready for continued local testing. It is not yet a production release: security regression checks, missing non-demo upload flows, operational alerting and deployment verification remain.")
p("Read the procedures to understand how the current application was assembled. Use the completion gates to decide what must happen before a real school relies on it. ‘Verified’ in this document always refers to the stated test and date; it does not certify every later code change or every Android device.")
heading("Document navigation", 2)
for anchor, title in chapters:
    paragraph = p("")
    paragraph.paragraph_format.space_after = Pt(3)
    link(paragraph, title, anchor=anchor)
p("The entries above are clickable in Word. Native headings also appear in Word’s Navigation Pane. Repository paths are relative to the Transit-App project root.")

heading(chapters[0][1], anchor="purpose").paragraph_format.page_break_before = True
p("The written requirements in Docs/Sarathy.docx govern functionality. Design/ supplies the visual references; Assets/ supplies existing branding and imagery. Backup/sarathy_app/ is a source of reusable implementation ideas. These directories remain reference material and are not edited by frontend development.")
p("The current source of truth is the approved school transportation scope, including later decisions to use Frappe with ERPNext and to recreate the Super Administrator experience inside native ERPNext Desk. The earlier public-transit direction and FastAPI backend are historical, not the architecture to extend.")
table(["Status term", "Meaning in this blueprint"], [
    ("Implemented", "A source implementation exists. It may still need configuration or verification."),
    ("Verified", "A specified test produced retained evidence. The date and limits matter."),
    ("Configuration needed", "Existing code requires environment-specific keys, mail, hostname or credentials."),
    ("Implementation gap", "Code or a complete user workflow is still missing; a provider key alone cannot fix it."),
    ("Release gate", "A concrete check or correction must pass before public deployment."),
], [1.5, 5.0])
p("Initial scope intentionally excludes student boarding or attendance recording, QR boarding, payments, public self-signup and dedicated vehicle GPS hardware. They should not reappear through templates or assumptions. Mobile GPS belongs to an assigned Driver’s phone; the application does not track children’s phones.")
p("Schools remain separate tenants. A tenant is an institution whose records and authority must stay isolated from other institutions. Settings, routes, staff and fleet belong to a school rather than being hard-coded for St. Carlos.")

heading(chapters[1][1], anchor="procedure")
p("The following is the development procedure reflected in the current tree and retained evidence. It records meaningful decisions and checks rather than every command attempted during development.")
table(["Stage", "Procedure and resulting implementation"], [
    ("1. Establish the scope", "Inspect written requirements, UI boards, branding and the backup implementation before choosing screens. Separate school transportation from the retired public-transit concept."),
    ("2. Organise the frontends", "Place Flutter and React implementations inside Frontend/. Reuse components and role navigation. Build forms, local state and preview workflows before connecting persistent data."),
    ("3. Check appearance and devices", "Exercise dark mode, narrow layouts and the physical Android build. Fix contrast and release map rendering; a debug-only map is insufficient evidence."),
    ("4. Adopt the approved backend", "Retire the FastAPI direction into Backend/prototypes/. Add the custom Sarathy Frappe app alongside ERPNext with isolated Docker services and persistent volumes."),
    ("5. Model authority and records", "Create school memberships, 24 custom DocTypes, scoped snapshots, validated commands, private file handling and permanent seed records. Make the server enforce permissions."),
    ("6. Connect both applications", "Add common login/MFA and typed adapters. Apply server snapshots after commands, preserve visible errors and keep local preview separate from connected data."),
    ("7. Implement real tracking", "Add consent, Android foreground collection, SQLite queuing and server validation. Distinguish live, stale and demonstration data. Simulate an actual network outage during phone testing."),
    ("8. Build native administration", "Create the Super Administrator Desk page with Sarathy styling, platform MFA, limited roles, school lifecycle actions, maps, reports and audit views."),
    ("9. Verify and record", "Run backend workflows, frontend tests, browser checks and a physical GPS trip. Package the connected APK with a checksum. Retain test artifacts without personal coordinates."),
    ("10. Document and close gates", "Create this blueprint first, then complete native API hardening, final recovery and image checks, repair remaining workflows and prepare deployment-specific configuration."),
], [1.5, 5.0])
p("Several checks changed the implementation: native authentication had to preserve incoming request fields; private uploads had to avoid cross-school duplicate-file permission errors; school-local dates had to govern certificate validity; Android release shrinking needed to preserve map platform-view methods. These are regression cases to retain when refactoring.")

heading(chapters[2][1], anchor="roles")
p("The three client experiences share records and rules. Flutter supports five mobile roles. React is the School Administrator portal and retains the earlier platform reference. The preferred Super Administrator interface is now the customised native ERPNext Desk workspace.")
table(["Role and client", "Authority and limits"], [
    ("Platform Super Administrator\nERPNext Desk", "Platform summaries, school onboarding, invitations, activation/suspension, fleet and trip summaries, reports and audit. Demo platform accounts see demo schools only. Aggregates exclude student/guardian details and private document binaries. No financial administration or System Manager role is granted."),
    ("School Administrator\nReact and Flutter", "Own school’s students, guardian relationships, staff invitations/review, vehicle registration and approval, routes, trips, notices, incidents, administrators and settings. Can resolve pending completion with a reason. Maintenance is readable; current write commands belong to Fleet Manager/Driver."),
    ("Fleet Manager\nFlutter", "Verified staff may manage operational fleet records, certificate submissions, scheduling, monitoring, maintenance and incident resolution. Cannot register/approve vehicles, review staff, manage administrators or publish school announcements."),
    ("Driver\nFlutter", "Assigned trips and vehicle records, own presence and completion, starting/resuming trips, incidents and manual operational logs. Only the assigned verified Driver publishes GPS for the active trip."),
    ("Attendant\nFlutter", "Assigned trip details, independent presence and completion, incidents and replacement confirmation. Cannot publish GPS; no tracking destination appears in role navigation."),
    ("Parent or Guardian\nFlutter", "Approved child relationships and relevant routes/trips, current bus location and school notices. No operational writes, staff private details or raw movement history. Account and notification-read actions remain available."),
], [1.7, 4.8])
p("Unverified staff receive a restricted personal workspace. An invitation, successful login, professional verification and a guardian relationship approval are different events. Signing in must never silently approve operational authority.")

heading(chapters[3][1], anchor="architecture")
p("Frappe runs the server-side application and supplies native users, permissions infrastructure, private files, background jobs and Desk. ERPNext is installed alongside the custom app. The business-specific school and transport rules live in Sarathy, so client screens do not depend on ERPNext accounting forms.")
paragraph = p("The framework supports remote methods and resource APIs; Sarathy deliberately exposes its narrower application contract. See ")
link(paragraph, "Frappe’s REST API documentation", "https://docs.frappe.io/framework/user/en/api/rest")
paragraph.add_run(" for the underlying mechanism.")
image("architecture.png", "Figure 1. One application backend serves all clients. Map assets also load directly in clients; the server adapter handles optional provider requests.", width=5.8)
p("The current local stack pins ERPNext v16.50.0, MariaDB 11.8 and Redis 7 Alpine. Separate backend, gateway, queue worker, scheduler and websocket services support it. Data and site files live in named volumes. Mobile refreshes the workspace about every 12 seconds and sends authenticated crew presence; current updates use polling, not a promised streaming transport.")
table(["Location", "Responsibility"], [
    ("Frontend/mobile/", "Flutter screens, reusable widgets, role navigation, models, connected state, API transport and durable GPS service."),
    ("Frontend/web/", "React/TypeScript school portal, editors, API adapters, commands, shared styling and MapLibre views."),
    ("Frontend/erpnext-desk/src/", "Authoritative native Desk page, platform JavaScript and CSS. Edit here, then run the asset synchronisation script."),
    ("Frontend/qa/ and releases/", "Browser/phone QA scripts and evidence; installable builds, build metadata and checksums."),
    ("Backend/frappe-bench-app/sarathy/", "Installable custom Frappe application: hooks, DocTypes, server services, native page and packaged assets."),
    ("Backend/scripts/, tests/, deploy/", "Repeatable setup, configuration, backup, asset sync and backend verification; Docker image and Compose hosting definitions."),
    ("Backend/prototypes/fastapi/", "Retired prototype kept for reference. It is not started by the Frappe setup procedure."),
    ("Frontend/docs/", "Current development checklist, this blueprint and frontend implementation notes. Original Docs/ remains untouched."),
], [2.4, 4.1])
p("Generated Desk assets under the Frappe package are deployment copies, not a second authoring location. Backend/scripts/sync-desk-assets.py copies the approved frontend sources, fonts, branding and locked MapLibre assets. Keep generated output synchronised rather than editing both copies independently.")

heading(chapters[4][1], anchor="records")
p("A DocType is Frappe’s definition of a record: fields, storage and behaviour. The 24 shipped custom types all begin with ‘Sarathy ’. Native Frappe User, File, Role and mail records support them.")
table(["Group", "Custom DocTypes"], [
    ("Tenancy and people, 5", "School; User Membership; Staff Profile; Student; Guardian Link."),
    ("Account controls, 4", "Session; Challenge; Invitation; Rate Limit."),
    ("Fleet and routes, 5", "Vehicle; Document; Route; Route Stop; Maintenance. Route Stop is a child table, not an independent school directory."),
    ("Trips and location, 4", "Trip; Crew Presence; Tracking Session; Location Sample."),
    ("Communication, 4", "Incident; Announcement; Notification; Notification Read."),
    ("Governance, 2", "Audit Event; Command Receipt."),
], [2.0, 4.5])
p("A School owns memberships, fleet, routes, students and trips. A membership joins a native account to its school and role. Guardian Link records connect an approved parent to a student. Trips reference their vehicle and crew and retain a route snapshot at start, preserving the journey that actually began even if a route is edited later.")
p("Documents have school-scoped metadata and private native File bytes. Tracking Session binds a trip to an authenticated Driver/device. Location Sample records individual readings. Audit Event records consequential actions. Command Receipt prevents a retry of the same request from applying the operation twice.")
heading("St. Carlos remains a real demonstration tenant", 2)
p("Seeding is one-time and non-destructive: when St. Carlos already exists, startup does not reset it. Edits, additional fictional records, trip history and verification actions persist across restarts. Automated backend tests create UUID-named tenants and clean their own fixtures rather than rebuilding St. Carlos.")
p("Real GPS testing used a clearly labelled QA trip. The short test’s raw personal coordinates were removed afterward; the completed trip and audit history were retained. Do not put real children’s identities, personal movement traces or real credentials into reusable demonstration fixtures.")
p("School preferences may reach authorised clients, so they are not a secret store. Provider keys, token secrets, encryption keys and database credentials belong in private site configuration or environment files. A database-only backup cannot recover private files or encrypted configuration by itself.")

heading(chapters[5][1], anchor="identity")
heading("Account and session flow", 2)
p("School-created invitations establish accounts and intended memberships. Passwords use native Frappe storage. Super Administrator, School Administrator and Fleet Manager require MFA; Driver, Attendant and Parent use password login. Real verification delivery needs an outgoing Frappe Email Account. The fixed demo code is permitted only for explicitly enabled demo users and demo schools; it is not a general production bypass.")
p("Opaque access tokens last 15 minutes. Refresh tokens last 14 days and rotate with the access token. Only keyed token hashes are stored. Every authenticated request checks current account, school and membership state, so suspension cannot be bypassed with an old client snapshot.")
p("Native Desk also requires application MFA. A native password cookie alone does not grant platform data access. The custom role selects the Sarathy page and limits the native user; it does not grant System Manager or complete an unrelated ERPNext accounting setup wizard.")
heading("Application transport and commands", 2)
p("React and Flutter call one logical dispatcher. A workspace snapshot is an authoritative, role-filtered set of records shaped for the UI. A DTO is simply the data shape sent over this boundary, rather than a database object handed directly to a screen.")
code('POST /api/method/sarathy.api.dispatch\n{"path":"/workspace","method":"GET","body":{}}')
p("Frappe wraps the result in a message property. Authenticated calls send the bearer token. Public login, verification, refresh, invitation and recovery calls deliberately omit it; an expired bearer can otherwise be rejected before the public handler runs.")
p("Workflow requests carry a command name, validated payload, idempotency key and optional expected version. Idempotency means a repeated request with the same identity and content returns the original result instead of repeating the change. Reusing its key for different content is rejected. Commands lock the school row where allocation must be serialised, check versions and permissions, commit records/audit and return an updated workspace. Clients cannot upload arbitrary replacement workspaces.")
heading("School isolation and native API release gate", 2)
p("Filtering a menu is not a security boundary. Server services enforce school ownership, role, assignment, verification and lifecycle rules before reading or changing records. Parent responses omit unrelated pupils and staff private records. Platform aggregates intentionally omit child/guardian details and private file bytes.")
p("The native Frappe surface requires additional restrictions because its generic contact and address methods were not designed as Sarathy school APIs. The current hardening uses a custom-account allowlist and trims unrelated ERP boot data. At this blueprint baseline, conflicting URL and legacy cmd dispatch still needs correction and regression testing. Native isolation must not be represented as complete until the actual executed method is covered. Existing ERP users without a Sarathy identifier retain their ordinary ERP permissions.")

heading(chapters[6][1], anchor="trips")
heading("Registration and operational readiness", 2)
p("A School Administrator registers and approves vehicles, reviews staff and creates student/guardian relationships. Document upload creates evidence; approval is a separate action. Current vehicle document upload/download supports private PNG, JPEG and PDF with signature checks and a 10 MiB limit. Invalid or expired required certificates prevent operational eligibility. Dates follow the school’s timezone, not the server’s UTC calendar.")
p("Scheduling checks the approved vehicle, verified crew and resource overlaps. A person assigned in different crew roles is still one resource. The school lock prevents concurrent requests from both allocating the same resource successfully. A route’s ordered stops are editable, while a started trip retains its snapshot.")
image("trip-lifecycle.png", "Figure 2. Main trip states and interruption path. Cancellation eligibility is validated by the command handler; the figure is a workflow guide, not an unrestricted transition API.", width=6.3)
heading("Presence, interruption and completion", 2)
p("Driver and Attendant independently confirm presence. The Driver starts only after both assigned crew have confirmed and both have recent authenticated presence, currently within 60 seconds with an unrevoked session. The Driver alone cannot manufacture the Attendant’s confirmation.")
p("An active trip may be interrupted with a reason. A School Administrator or Fleet Manager can assign an eligible replacement Attendant while interrupted. Replacement resets the relevant confirmation. The new Attendant confirms before the Driver can resume; the original crew member’s confirmation is not inherited.")
p("Completion is also independent. Driver completion alone produces completionPending. Both actual confirmations complete the trip. A School Administrator can resolve missing completion with a recorded reason, without setting a fictional Attendant confirmation. Completed and cancelled journeys retain their history and reject later GPS publication.")
heading("One feature traced through the layers", 2)
p("When a Driver presses Start, the Flutter screen calls connected application state, which sends the trip command through the dispatcher. commands.py validates membership, assignment, vehicle/certificate eligibility, overlap and fresh crew presence. It updates Trip and audit records and returns the new workspace. The UI replaces its state from that response. GPS collection starts only through the authorised tracking flow and explicit device consent. A disabled button improves usability; the server checks make the operation safe.")

heading(chapters[7][1], anchor="tracking")
heading("Collection and offline delivery", 2)
p("Only the assigned verified Driver can enable collection for an active trip. Android requests location permission and displays an ongoing foreground-service notification. A parent viewing a bus map does not need to share their own location. Default collection is approximately every 10 seconds.")
p("Before upload, SQLite stores each sample’s UUID, capture timestamp and sequence. Tracking sessions bind the trip, Driver, login and device; a new session invalidates an older active one. The server supplies a sequence starting point. Sequence values stay within the platform integer range.")
p("Batches contain at most 100 readings. Acknowledgements and explicit rejections remove individual queue items; a failed connection retains them. Old-session samples are quarantined instead of being silently relabelled as new data. The server checks finite/ranged coordinates, capture times, accuracy, speed, ordering, consistent retries and implausible movement. A delayed upload cannot rewind the current bus position or pretend that an old reading was captured now.")
p("Screens label GPS versus demo provenance and distinguish live, stale/last-known and completed states. The short verified phone workflow covered foreground collection, an outage, replay and completion shutdown. Force-stop, reboot, manufacturer battery policies and long background shifts still need a dedicated reliability matrix. Mock device locations are rejected by the mobile collector.")
heading("Street maps, search and road routes", 2)
paragraph = p("MapLibre renders themed vector maps in Flutter and the web. The installed versions are pinned in the project rather than chosen from the newest documentation. The ")
link(paragraph, "MapLibre Flutter documentation", "https://maplibre.org/flutter-maplibre/docs/")
paragraph.add_run(" explains the renderer. Gold/charcoal day and night styling should preserve legible street labels, overlays, stops and selection states.")
paragraph = p("OpenStreetMap supplies underlying map data; ")
link(paragraph, "OpenFreeMap", "https://openfreemap.org/quick_start/")
paragraph.add_run(" serves the current keyless street-map resources. Visible OpenStreetMap/OpenMapTiles/OpenFreeMap attribution must remain. MapLibre is the renderer, not the map database or a live vehicle data source.")
paragraph = p("The server has an optional ")
link(paragraph, "Geoapify routing adapter", "https://apidocs.geoapify.com/docs/routing/")
paragraph.add_run(" for address search and bus road geometry, distance and duration. Its key stays on the server. A missing key produces an explicit unavailable response for those operations; the street map still works. Provider routes are not traffic-aware in the current implementation.")
p("Manual coordinates and ordered stops remain usable without Geoapify. Dashed connections between stops are schematic connections, not road directions. Estimated arrival times, proximity notifications, geofences and deviation detection are implementation gaps: the tracking response currently returns no ETA, and scheduled jobs do not calculate those alerts. Adding a key alone does not implement them.")
p("The core is open source, with an optional hosted provider. Any provider’s licensing, availability and operational limits remain deployment considerations. Future provider changes should stay inside maps.py and the map-style contract rather than being spread across role screens.")

heading(chapters[8][1], anchor="interface")
p("Use the original reference layout and branding consistently across clients: Poppins application typography, Sarathy yellow/gold, charcoal surfaces, clear cards, status chips, consistent navigation and readable forms. This technical document uses a separate reading-oriented type style. Product screens should never expose implementation detail unless it helps the user decide what to do.")
p("Dark mode must cover surfaces, text, borders, inputs, menus, disabled controls, dialogs, tables, validation, map popups and attribution. Fix shared theme tokens first; isolated hard-coded white/black overrides cause the invisible elements already reported during development. Validate both day and night maps on a release Android build.")
p("The custom native Desk has nine destinations: Dashboard, Schools, User Management, Approvals and Review, Fleet Overview, Platform Analytics, Reports, Audit Logs and Platform Settings. Platform approval views support platform oversight; routine school staff and vehicle approval authority stays with School Administrators. CSV exports escape spreadsheet-formula content.")
p("Native ERPNext assets are served from the backend origin at /desk/sarathy-platform. The experience includes native login, application MFA, scoped summaries, school invitations/onboarding and activation/suspension. The React platform view remains useful as a design reference but is not the selected final Super Administrator shell.")

heading(chapters[9][1], anchor="runbook")
heading("Start or resume the local development stack", 2)
bullets([
    "From the Transit-App repository root, inspect git status and preserve unrelated changes. Keep Docs/, Design/, Assets/ and Backup/ unchanged.",
    "Ensure Docker and the pinned development toolchains are available. Run python Backend/scripts/setup-local.py. The script synchronises assets, builds the image, creates or resumes the site, migrates and seeds only when appropriate. It preserves existing volumes.",
    "Open the API/native ERPNext origin at http://127.0.0.1:8001. The custom platform page is /desk/sarathy-platform. Start React from Frontend/web using npm run dev for the local portal, normally port 5173.",
    "Use connected client configuration for persistent data; preview mode is a separate local demonstration. For USB Android access, adb reverse tcp:8001 tcp:8001 forwards the phone’s local API port to this computer while connected.",
    "Read safe test summaries rather than printing private environment files or unfiltered Frappe tracebacks, which can include configuration secrets.",
], numbered=True)
heading("Change a feature without scattering the logic", 2)
bullets([
    "Locate the written rule and affected role. Decide the screen behaviour, allowed server transition and expected failure before editing.",
    "Add reusable UI/state changes in the appropriate Frontend application. Keep transport in its API adapter rather than embedding network calls throughout widgets.",
    "Place authoritative validation in a scoped backend service/command. Add or migrate DocType fields when the record model changes; do not edit the database manually.",
    "Update the request/response adapter, error states and any mock equivalent. After commands, use the server result as the authoritative state.",
    "Run the affected meaningful tests, then the required cross-role/device checks. Record what actually passed, the build and the remaining limits in the checklist.",
], numbered=True)
heading("Verification and Android build commands", 2)
code("python Backend/scripts/test-backend.py")
p("This runs real identity, tracking, workflow and platform suites in temporary tenants. Keep backend services running and inspect private diagnostics on failure. Authentication, tenant isolation and lifecycle changes require real server tests, not only mocked client tests.")
p("From Frontend/mobile/, run the Flutter commands below. The final two lines form one build command.")
code("flutter analyze\nflutter test\nflutter build apk --release " + chr(92) + "\n  --dart-define=SARATHY_API_BASE_URL=http://127.0.0.1:8001")
p("For React, use the scripts in Frontend/web/package.json for tests and production build. Browser QA scripts under Frontend/qa exercise real pages and persistence. Check their environment options before using them against any non-test site.")
p("Install a built APK with adb install -r followed by its path. Confirm installed package version, map rendering, permission prompts, GPS provenance, queue replay and completion. Do not interrupt calls or other apps. Recheck device authorisation rather than claiming an installation succeeded when no phone is connected.")
heading("Portable hosting procedure", 2)
p("A suitable VPS or managed Frappe service can host the same backend while both frontends connect to its HTTPS origin. A stable API hostname keeps client configuration independent of the hosting company. Native ERPNext is itself a website; the React portal may be served separately. Ordinary static hosting alone cannot run MariaDB, Redis, Python workers and the scheduler.")
paragraph = p("Hostinger offers a Docker-capable VPS route; see its ")
link(paragraph, "official Docker VPS guide", "https://www.hostinger.com/support/8306612-how-to-use-the-docker-vps-template-at-hostinger/")
paragraph.add_run(". No hosting account has been provisioned or charged for this work. Choose capacity from measured fleet load rather than treating sleeping test hosting as reliable tracking infrastructure.")
bullets([
    "Build the pinned image with Backend/deploy/Dockerfile and use compose.production.yml, which packages source instead of using local bind mounts.",
    "Prepare fresh secrets for a fresh environment. During migration, retain the existing site encryption keys and token secret along with its database and files. Keep env/config files private and outside Git.",
    "Bootstrap or restore the site, migrate, then configure the public API URL and exact React origins with configure-site.py. Keep MariaDB/Redis off public host ports.",
    "Configure DNS, gateway TLS, outgoing email and the optional Geoapify key. Verify delivery and provider responses rather than inferring them from saved settings.",
    "Set VITE_API_BASE_URL for React and SARATHY_API_BASE_URL for Flutter, rebuild/install and test through the public HTTPS address. Replace development signing with the intended controlled release signing process.",
    "Exercise cross-school access denial, account suspension, private downloads, trip/GPS workflows, restart persistence, backup recovery and representative load before inviting a real school.",
], numbered=True)
heading("Backup and recovery procedure", 2)
p("Run python Backend/scripts/backup.py locally, or append --production for the production stack. A recoverable set includes SQL, public and private file archives and site configuration. Protect the output because it contains secrets; copy it securely off-server. A successful backup command alone is not proof of recovery.")
p("Restore into an isolated new site first using Frappe’s restore command with the SQL and both file archives, then migrate. Preserve destination database connectivity while restoring source encryption and token keys. Verify record counts, a login, a private document download and the permanent demonstration school. Only a planned migration should replace a running site. Never delete persistent volumes to ‘refresh’ the demo.")

heading(chapters[10][1], anchor="evidence")
p("The evidence below was retained on 4 December 2026. It is historical test evidence for those builds. The native-boundary changes made after the last successful Desk run still need complete regression verification. File existence and prior passing logs do not prove the latest tree is fully green.")
table(["Area", "Recorded result and practical limit"], [
    ("Flutter", "Analysis clean; 70 tests passed, one opt-in live test skipped by default. A separate live-backend test passed. Release APK built. Evidence: mobile-final-analysis.log, mobile-final-tests.log, mobile-live-backend.log, mobile-final-build.log."),
    ("React", "29 tests and production build passed. Browser checks recorded 40 pages at desktop/mobile widths, actual street maps, save/reload and private document byte equality/access denial. Evidence: web-final-tests.log, web-final-build.log, frappe-web-check.json."),
    ("Native ERPNext Desk", "18 responsive page checks across nine destinations passed, including MFA, role scope, map stops, school actions and CSV. Evidence: erpnext-desk-check.json. Later native API hardening is a new release gate."),
    ("Physical Android GPS", "A142 test used real GPS with approximately 1.9 m reported accuracy. Two samples queued during a 35-second API outage and replayed. Independent completion ended the trip and stopped foreground collection. Evidence: android-live-gps-check.json. Long background reliability is not established."),
    ("Backend", "Identity, tracking, allocation, school isolation, private files, completion and platform groups passed in retained runs. Counts differ by suite revision; rerun the full current suite after the native boundary fix."),
    ("Persistence and recovery", "Permanent school survived restarts. SQL, file and configuration backup exists. An earlier fresh production-image installation passed. Final image installation and an isolated restore drill remain outstanding."),
], [1.6, 4.9])
p("Frontend evidence is under Frontend/qa/artifacts/. Backend test logs and private backup sets are under Backend/artifacts/. Keep sensitive diagnostics private. A local check does not establish public TLS, SMTP delivery, a provider’s uptime or hosted capacity.")
heading("Connected Android artifact", 2)
p("Frontend/releases/sarathy-connected-demo-1.2.0.apk is version 1.2.0, build code 4, approximately 105.1 MB. The retained SHA-256 is shown below. It is a connected testing build using a local USB API origin and development signing, not a store-ready production release.")
code("bb4f72d45d62a1a1c70a57879498922f73b51a113b12c0b3c9d2ea26bb87004a")

heading(chapters[11][1], anchor="completion")
p("Complete these in dependency order. Preserve St. Carlos and user edits throughout; use isolated fixtures for destructive tests. A missing implementation and a missing external credential require different work.")
table(["Priority", "Work and acceptance condition"], [
    ("1. Native security gate", "Correct URL/legacy cmd disagreement and test the actual HTTP dispatcher, raw resources/v2 APIs, boot sanitisation, signup denial and normal Desk use. Rerun current backend and Desk suites before exposing the site."),
    ("2. Non-demo readiness", "Implement full staff identity/licence binary upload and private retrieval. Current clients collect references while real staff validation expects attached files. Add persisted vehicle photographs instead of the current presence flag. Test with non-demo accounts."),
    ("3. Membership selection", "Add a school selector when one account has several memberships. Backend supports schoolId/ambiguity errors; current login UIs submit only contact/password. Verify account switching does not mix school state."),
    ("4. Tracking intelligence", "Define and implement ETA, stop proximity, geofences and route deviation, including stale data, false positives, privacy, thresholds and notification delivery. Current maps and optional road routes do not provide this engine."),
    ("5. Recovery and packaging", "Rebuild the final production image; prove fresh install, repeatable migration, restart persistence and isolated backup restore. Refresh release notes, checksums and verification report. Keep native Desk generated assets reproducible."),
    ("6. Environment and operations", "Choose host/domain; configure exact HTTPS origins, mail and optional Geoapify. Verify real delivery, deployment-specific secrets, off-server backups, controlled signing, logs/retention and support procedures."),
    ("7. Pilot verification", "Test long Android shifts, battery policies, outages/restarts and representative concurrent fleets. Pilot with a controlled institution only after security, eligibility and recovery gates pass."),
], [1.65, 4.85])
p("Current raw GPS retention defaults to 90 days and is configurable. Existing jobs clean old samples and expired account-control records; they do not calculate arrival or deviation alerts. Retention and access must be reviewed for the actual operating institution before real personal data is collected.")
p("A completion claim should name the build, environment, tested workflows and unresolved limitations. The frontend mock phase, connected local demonstration, controlled pilot and production operation are distinct milestones. Finishing one must not silently imply the next.")

heading(chapters[12][1], anchor="learning").paragraph_format.page_break_before = True
heading("Read the code from a visible action inward", 2)
p("Start with one screen you understand, such as Driver trip details. Follow its button into connected state, then the API adapter, dispatcher and command service. Read the stored record and the returned workspace last. This makes each abstraction answer a practical question: what the user requested, who may do it, what changes and how the screen learns the result.")
table(["Source", "What to learn or change there"], [
    ("services/identity.py", "Login, invitation, MFA, token rotation and native account integration."),
    ("services/store.py and workspace.py", "School scope, eligibility, shared helpers and role-specific responses."),
    ("services/commands.py", "Business actions, transitions, allocation locks, idempotency and audit."),
    ("services/tracking.py and maps.py", "Validated GPS ingestion/current position; map styles and optional provider adapters."),
    ("services/platform_desk.py and native_boundary.py", "Native Super Administrator authority, platform MFA and generic framework API restrictions."),
    ("services/files.py, seed.py and jobs.py", "Private bytes, permanent demo creation and scheduled cleanup."),
    ("Frontend/mobile/lib/data/", "Mobile API client, connected state and durable tracking service."),
    ("Frontend/web/src/api/", "Web request/response adaptation, commands and their tests."),
    ("Backend/tests/ and Frontend/qa/", "Executable examples of permitted and denied workflows, not just happy-path demonstrations."),
], [2.6, 3.9])
p("Backend service paths in the table are relative to Backend/frappe-bench-app/sarathy/sarathy/. DocType definitions are under its sarathy/doctype/ directory. Native frontend authoring remains under Frontend/erpnext-desk/src/.")
heading("Short glossary", 2)
table(["Term", "Plain meaning"], [
    ("Frontend / backend", "The interface on the device / the server enforcing shared records and rules."),
    ("Tenant / actor", "A school whose records are isolated / the authenticated user and membership performing an action."),
    ("Snapshot / command", "The authorised state returned to a client / a request to perform one permitted business action."),
    ("Idempotency", "Retrying the same request safely without applying its change twice."),
    ("Geocoding / routing / ETA", "Finding coordinates for an address / calculating a road path / estimating arrival time. These are separate capabilities."),
    ("Foreground location service", "Android collection with a visible ongoing notification; it does not guarantee survival of force-stop or every battery policy."),
    ("Migration / restore", "Updating record structure for a new version / recovering records and files from a backup."),
], [2.1, 4.4])
p("Maintain the visible progress list in Frontend/docs/development-checklist.md and its machine-readable companion Backend/development-status.json. Update this blueprint when architecture, role authority, record relationships or release readiness changes. Record evidence first, then mark a task verified.")

doc.save(OUTPUT)
print(OUTPUT)
