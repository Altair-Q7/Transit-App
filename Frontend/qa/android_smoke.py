"""Exercise only the installed Sarathy frontend on an authorised Android.

The app process is restarted with fictional in-memory state. No external
account or service is contacted. Each input and screenshot checks app focus.
"""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET

ADB = os.environ.get('ADB', '/home/altair/Softwares/android-sdk/platform-tools/adb')
PACKAGE = 'in.sarathy.schooldemo'
OUT = Path(__file__).resolve().parent / 'artifacts'
PAGES = {
    'School Administrator': [
        'Dashboard', 'Students & Parents', 'Staff Management', 'Fleet & Vehicles',
        'Routes & Stops', 'Trip Scheduling', 'Trip Monitoring', 'Maintenance',
        'Announcements', 'Incidents & Reports', 'School Settings',
    ],
    'Fleet Manager': [
        'Dashboard', 'Fleet & Vehicles', 'Routes & Stops', 'Trip Scheduling',
        'Trip Monitoring', 'Maintenance', 'Announcements', 'Incidents & Reports',
        'Documents & Compliance', 'Staff Directory',
    ],
    'Driver': [
        'Dashboard', 'My Trips', 'Trip Monitoring', 'My Vehicle', 'Announcements',
        'Incidents & Reports',
    ],
    'Attendant': [
        'Dashboard', 'My Trips', 'Safety & Care', 'Announcements', 'Incidents & Reports',
    ],
    'Parent / Guardian': [
        'Dashboard', 'Trip History', 'Trip Monitoring', 'My Children', 'Announcements',
    ],
}


class AndroidSmoke:
    def __init__(self, role, dark=False):
        self.role = role
        self.dark = dark
        self.nodes = None
        self.width, self.height = 1084, 2412
        self.record = {'role': role, 'login': 'pending', 'pages': []}
        self.result = {'schema_version': 2, 'navigation': 'workspace-drawer', 'theme': 'dark' if dark else 'light', 'device': {}, 'roles': [self.record], 'checks': [], 'screenshots': []}

    def adb(self, *args, binary=False):
        return subprocess.check_output(
            [ADB, *args], text=not binary, stderr=subprocess.DEVNULL, timeout=30,
        )

    def guard_focus(self):
        windows = self.adb('shell', 'dumpsys', 'window')
        if not any(PACKAGE in line for line in windows.splitlines() if 'mCurrentFocus=' in line):
            raise AssertionError('Sarathy is not the focused app; stopping input.')

    def hierarchy(self, refresh=False):
        self.guard_focus()
        if self.nodes is None or refresh:
            self.adb('shell', 'uiautomator', 'dump', '/sdcard/sarathy-ui.xml')
            xml = self.adb('shell', 'cat', '/sdcard/sarathy-ui.xml')
            self.nodes = [node for node in ET.fromstring(xml).iter('node') if node.get('package') == PACKAGE]
            if not self.nodes:
                raise AssertionError('No Sarathy UI nodes; stop without reading another application.')
        return self.nodes

    @staticmethod
    def label(node):
        return (node.get('content-desc') or node.get('text') or '').strip()

    def locate(self, text, *, prefix=False, clickable=None):
        for node in self.hierarchy():
            value = self.label(node)
            if value != text and not (prefix and value.startswith(text)):
                continue
            if clickable is not None and (node.get('clickable') == 'true') != clickable:
                continue
            return node
        return None

    def tap_node(self, node):
        self.guard_focus()
        bounds = list(map(int, re.findall(r'\d+', node.get('bounds'))))
        self.adb('shell', 'input', 'tap', str((bounds[0] + bounds[2]) // 2), str((bounds[1] + bounds[3]) // 2))
        self.nodes = None
        time.sleep(.35)

    def swipe(self, down=False):
        self.guard_focus()
        # This x coordinate stays inside the phone drawer, away from its scrim.
        x = str(int(self.width * .32))
        top, bottom = str(int(self.height * .29)), str(int(self.height * .83))
        self.adb('shell', 'input', 'swipe', x, top if down else bottom, x, bottom if down else top, '220')
        self.nodes = None
        time.sleep(.2)

    def tap(self, text, *, prefix=False, scroll=False, clickable=None):
        for _ in range(7 if scroll else 1):
            node = self.locate(text, prefix=prefix, clickable=clickable)
            if node is not None:
                self.tap_node(node)
                return
            if scroll:
                self.swipe()
        raise AssertionError(f'Sarathy control not found: {text}')

    def check(self, text, *, prefix=False):
        assert self.locate(text, prefix=prefix) is not None, f'Sarathy screen missing: {text}'
        self.result['checks'].append(text)

    def check_page(self, title):
        # Exact, non-clickable page text excludes the drawer item and breadcrumb.
        assert self.locate(title, clickable=False) is not None, f'Primary page heading missing: {title}'
        assert self.locate('Open navigation') is not None, 'Workspace toolbar missing'
        assert self.locate('Close navigation') is None, 'Drawer did not close'
        if title not in self.record['pages']:
            self.record['pages'].append(title)

    def screenshot(self, name):
        self.guard_focus()
        filename = f'android-{name}.png'
        (OUT / filename).write_bytes(self.adb('exec-out', 'screencap', '-p', binary=True))
        self.result['screenshots'].append(filename)

    def open_drawer(self):
        self.tap('Open navigation')
        # Restore retained scroll only when the header is outside the viewport.
        # Most phone-sized menus already show the header without a gesture.
        for _ in range(4):
            if self.locate('Close navigation') is not None:
                break
            self.swipe(down=True)
        self.check('Close navigation')

    def navigate(self, title):
        self.open_drawer()
        self.tap(title, scroll=True, clickable=True)
        self.check_page(title)
        if self.dark and title == 'Trip Monitoring':
            self.screenshot(self.role.lower().replace(' / ', '-').replace(' ', '-') + '-dark-monitoring')
        print(f'{self.role}: {title} passed', flush=True)

    def back(self):
        self.guard_focus()
        self.adb('shell', 'input', 'keyevent', 'KEYCODE_BACK')
        self.nodes = None
        time.sleep(.35)

    def enable_dark(self):
        self.open_drawer()
        self.tap('App preferences', scroll=True, clickable=True)
        self.check('Make it yours')
        switch = self.locate('Dark appearance', prefix=True)
        assert switch is not None, 'Dark appearance switch missing'
        if switch.get('checked') != 'true':
            self.tap_node(switch)
        self.nodes = None
        switch = self.locate('Dark appearance', prefix=True)
        assert switch is not None and switch.get('checked') == 'true', 'Dark appearance did not activate'
        self.result['checks'].append('Dark appearance enabled through real preferences')
        self.screenshot(self.role.lower().replace(' / ', '-').replace(' ', '-') + '-dark-preferences')
        self.back()
        self.check_page('Dashboard')

    def sign_in(self, suffix):
        self.result['device'] = {
            key: self.adb('shell', 'getprop', prop).strip()
            for key, prop in [('model', 'ro.product.model'), ('android', 'ro.build.version.release')]
        }
        sizes = re.findall(r'(\d+)x(\d+)', self.adb('shell', 'wm', 'size'))
        if sizes:
            self.width, self.height = map(int, sizes[-1])
        self.adb('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP')
        self.adb('shell', 'wm', 'dismiss-keyguard')
        self.adb('shell', 'am', 'force-stop', PACKAGE)
        self.adb('shell', 'am', 'start', '-W', '-n', f'{PACKAGE}/.MainActivity')
        time.sleep(2)
        self.tap('Let’s get started')
        self.tap(self.role)
        self.tap('Sign in', scroll=True)
        if self.role in ['School Administrator', 'Fleet Manager']:
            self.check('Verify your account.')
            fields = [node for node in self.hierarchy() if node.get('class') == 'android.widget.EditText']
            assert fields, 'OTP field not exposed'
            self.tap_node(fields[0])
            self.guard_focus()
            self.adb('shell', 'input', 'text', '246810')
            self.nodes = None
            self.back()  # Dismiss only the demo OTP keyboard.
            self.tap('Verify and continue', scroll=True)
        self.check_page('Dashboard')
        self.record['login'] = 'passed'
        if self.dark:
            self.enable_dark()
        self.screenshot(f'{suffix}-dashboard')
        self.open_drawer()
        # Flutter may merge the school and role labels into one semantic node.
        assert any(self.role in self.label(node) for node in self.hierarchy()), 'Workspace role identity missing'
        self.screenshot(f'{suffix}-drawer')
        self.tap('Close navigation')
        self.check_page('Dashboard')

    def run(self, pages, suffix):
        self.sign_in(suffix)
        for page in pages:
            if page != 'Dashboard':
                self.navigate(page)
            if self.role == 'School Administrator' and page == 'Staff Management':
                self.tap('Invite staff', scroll=True)
                self.check('Invite transport staff')
                self.screenshot('school-admin-invite')
                self.back()
                self.check_page('Staff Management')
            if self.role == 'School Administrator' and page == 'Fleet & Vehicles':
                self.tap('Register vehicle', scroll=True)
                self.check('Register vehicle')
                self.check('Step 1 of 5 · Vehicle details')
                self.screenshot('school-admin-vehicle-wizard')
                self.back()
                self.check_page('Fleet & Vehicles')
        self.navigate('Dashboard')
        if self.dark and self.role in ['Driver', 'Attendant', 'Fleet Manager']:
            self.open_drawer()
            self.tap('My profile', scroll=True, clickable=True)
            self.check('My profile')
            self.tap('My profile & documents', prefix=True, scroll=True, clickable=True)
            self.check('My documents')
            self.screenshot(f'{suffix}-personal-documents')
            self.result['checks'].append('Personal staff documents opened in dark mode')
            self.back()
            self.back()
            self.check_page('Dashboard')
        self.screenshot(f'{suffix}-final-dashboard')
        self.result['status'] = 'passed'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--role', choices=list(PAGES), required=True)
    parser.add_argument('--pages', metavar='START-END', help='Optional inclusive 1-based menu range, e.g. 1-6 or 7-11; creates a separate chunk report.')
    parser.add_argument('--dark', action='store_true', help='Enable and verify Dark appearance through the actual in-app preferences before page checks.')
    args = parser.parse_args()
    pages = PAGES[args.role]
    chunk = ''
    if args.pages:
        match = re.fullmatch(r'(\d+)-(\d+)', args.pages)
        if not match:
            parser.error('--pages must use the form START-END, for example 1-6')
        start, end = map(int, match.groups())
        if not 1 <= start <= end <= len(pages):
            parser.error(f'--pages must stay within 1-{len(pages)} for this role')
        pages = pages[start - 1:end]
        chunk = f'-pages-{start}-{end}'
    OUT.mkdir(exist_ok=True)
    suffix = args.role.lower().replace(' / ', '-').replace(' ', '-')
    if args.dark:
        suffix += '-dark'
    smoke = AndroidSmoke(args.role, dark=args.dark)
    smoke.result['requested_pages'] = pages
    try:
        smoke.run(pages, suffix)
    except Exception as error:
        smoke.result['status'] = 'failed'
        smoke.result['failure'] = str(error)
        raise
    finally:
        (OUT / f'android-smoke-{suffix}{chunk}.json').write_text(json.dumps(smoke.result, indent=2) + '\n')


if __name__ == '__main__':
    main()
