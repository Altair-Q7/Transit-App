"""Check the separately installed offline demo on an explicitly chosen Android.

Example: python offline_android.py --serial emulator-5580 --reset-demo
Only in.sarathy.schooldemo.offline is restarted/reset. Never targets the
connected app, enables connectivity, or supplies credentials to another app.
"""

import argparse
import json
from pathlib import Path
import re
import subprocess
import time

import android_smoke as smoke

PACKAGE = 'in.sarathy.schooldemo.offline'
ACTIVITY = 'in.sarathy.schooldemo.MainActivity'
OUT = Path(__file__).resolve().parent / 'artifacts'
smoke.PACKAGE = PACKAGE


class OfflineAndroid(smoke.AndroidSmoke):
    def __init__(self, serial):
        super().__init__('School Administrator', dark=True)
        self.serial = serial
        self.result.update(package=PACKAGE, serial=serial, roles=[],
                           mode='offline-release', checks=[], status='running')

    def adb(self, *args, binary=False):
        return subprocess.check_output(
            [smoke.ADB, '-s', self.serial, *args], text=not binary,
            stderr=subprocess.DEVNULL, timeout=35,
        )

    def network_proof(self):
        states = {name: self.adb('shell', 'settings', 'get', 'global', name).strip()
                  for name in ['airplane_mode_on', 'wifi_on', 'mobile_data']}
        assert states == {'airplane_mode_on': '1', 'wifi_on': '0', 'mobile_data': '0'}, states
        self.result['network'] = states
        self.result['checks'].append('Airplane mode on; Wi-Fi and mobile data disabled')
        package = self.adb('shell', 'dumpsys', 'package', PACKAGE)
        block = package.split('requested permissions:', 1)[-1].split('install permissions:', 1)[0]
        requested = sorted(set(re.findall(r'android\.permission\.[A-Z_]+', block)))
        forbidden = {'android.permission.INTERNET', 'android.permission.ACCESS_FINE_LOCATION',
                     'android.permission.ACCESS_COARSE_LOCATION', 'android.permission.ACCESS_BACKGROUND_LOCATION'}
        assert not forbidden.intersection(requested), requested
        self.result['requestedPermissions'] = requested
        self.result['checks'].append('Offline release requests no Internet or device location permission')

    def cold_login(self, role):
        self.role = role
        self.record = {'role': role, 'login': 'pending', 'pages': []}
        self.result['roles'].append(self.record)
        self.adb('shell', 'am', 'force-stop', PACKAGE)
        self.adb('shell', 'am', 'start', '-W', '-n', f'{PACKAGE}/{ACTIVITY}')
        self.nodes = None
        time.sleep(1.5)
        # The route exposes this seeded-demo badge to Android accessibility.
        # The separate offline banner is visually captured in screenshots; the
        # Navigator's semantic boundary omits its outside-route sibling.
        self.check('FICTIONAL DEMO')
        self.tap('Let’s get started')
        self.tap(role)
        self.tap('Sign in', scroll=True)
        if role in ['School Administrator', 'Fleet Manager']:
            self.check('Verify your account.')
            self.enter_field(0, '246810')
            self.tap('Verify and continue', scroll=True)
        self.check_page('Dashboard')
        self.record['login'] = 'passed'
        self.enable_dark()
        self.screenshot(f'offline-{len(self.result["roles"]):02d}-{role.split()[0].lower()}')
        print(f'PASS offline cold login: {role}', flush=True)

    def enter_field(self, index, value):
        fields = [n for n in self.hierarchy(refresh=True)
                  if n.get('class') == 'android.widget.EditText']
        assert len(fields) > index, f'Field {index} not exposed'
        self.tap_node(fields[index])
        self.guard_focus()
        self.adb('shell', 'input', 'text', value.replace(' ', '%s'))
        self.nodes = None
        self.back()  # Dismiss only the demo keyboard.

    def contains(self, text, scroll=False):
        for _ in range(7 if scroll else 1):
            if any(text in self.label(n) for n in self.hierarchy()):
                return True
            if scroll:
                self.swipe()
        return False

    def top(self):
        for _ in range(4):
            self.swipe(down=True)

    def assigned_trip(self):
        self.tap('View assigned trip', scroll=True)
        assert self.contains('TRP-1042'), 'The test must operate on the shared Route A trip'

    def complete_own_trip(self):
        self.tap('Open active trip', scroll=True)
        assert self.contains('TRP-1042')
        self.top()
        label = ('End trip · confirm my completion' if self.role == 'Driver'
                 else 'Confirm my completion')
        # The long trip page can fling past this narrow action at emulator
        # density. Move slowly in short steps rather than skipping its viewport.
        for _ in range(18):
            node = self.locate(label)
            if node is not None:
                self.tap_node(node)
                break
            x = str(int(self.width * .32))
            self.adb('shell', 'input', 'swipe', x, str(int(self.height * .72)),
                     x, str(int(self.height * .52)), '550')
            self.nodes = None
            time.sleep(.2)
        else:
            raise AssertionError(f'Completion action missing: {label}')
        self.tap('Confirm my completion')  # Independent completion dialog.
        self.back()

    def verify_parent_completion(self):
        # The dashboard correctly advances to the afternoon trip after pickup
        # completes. Verify the completed morning journey in its history instead.
        self.navigate('Trip History')
        self.tap('History', scroll=True)
        self.tap('Morning pickup', prefix=True, scroll=True)
        assert self.contains('Completed', scroll=True)
        assert self.contains('23 Nov', scroll=True)
        self.result['checks'].append('Independent Driver and Attendant completion persists in Parent trip history')
        self.screenshot('offline-parent-completed')

    def run_demo(self):
        self.result['device'] = {key: self.adb('shell', 'getprop', prop).strip()
                                 for key, prop in [('model', 'ro.product.model'), ('android', 'ro.build.version.release')]}
        dimensions = re.findall(r'(\d+)x(\d+)', self.adb('shell', 'wm', 'size'))
        if dimensions:
            self.width, self.height = map(int, dimensions[-1])
        self.network_proof()
        notice = 'OFFLINE-QA-' + str(int(time.time()))
        self.cold_login('School Administrator')
        for page in ['Students & Parents', 'Staff Management', 'Announcements']:
            self.navigate(page)
        self.tap('Create announcement', scroll=True)
        self.check('Compose announcement')
        self.enter_field(0, notice)
        self.enter_field(1, 'Published in airplane mode and retained after restart')
        self.tap('Publish announcement', scroll=True)
        assert self.contains(notice, scroll=True)
        self.result['checks'].append('School Administrator publishes an announcement with all network disabled')
        self.screenshot('offline-admin-published')

        self.cold_login('Parent / Guardian')
        for page in ['My Children', 'Trip History', 'Announcements']:
            self.navigate(page)
        assert self.contains(notice, scroll=True), 'Parent did not receive the saved school notice'
        self.result['checks'].append('Parent sees the Administrator announcement after a real force-stop/relaunch')
        self.screenshot('offline-parent-notice')

        self.cold_login('Fleet Manager')
        for page in ['Fleet & Vehicles', 'Trip Scheduling', 'Staff Directory']:
            self.navigate(page)
        self.cold_login('Driver')
        self.assigned_trip()
        self.tap('Confirm my presence', scroll=True)
        assert self.contains('Your presence is confirmed', scroll=True)
        self.result['checks'].append('Assigned Driver confirms only their own presence')
        self.screenshot('offline-driver-confirmed')

        self.cold_login('Attendant')
        self.assigned_trip()
        self.tap('Confirm my presence', scroll=True)
        self.top()
        assert self.contains('Ready to start')
        self.result['checks'].append('Attendant sees retained Driver confirmation and independently makes the trip ready')
        self.screenshot('offline-attendant-ready')
        self.cold_login('Driver')
        self.assigned_trip()
        self.tap('Start trip', scroll=True)
        assert self.contains('Simulated trip-scoped location sharing', scroll=True)
        self.result['checks'].append('Driver starts the ready trip after another cold start')
        self.screenshot('offline-driver-started')

        self.cold_login('Parent / Guardian')
        assert self.contains('THE JOURNEY IS UNDERWAY', scroll=True)
        self.navigate('Trip Monitoring')
        assert self.contains('SIMULATED LOCATION', scroll=True)
        self.result['checks'].append('Parent sees the newly active shared trip and bundled simulated map offline')
        self.screenshot('offline-parent-active-map')
        self.cold_login('Driver')
        self.complete_own_trip()
        self.cold_login('Attendant')
        self.complete_own_trip()
        self.cold_login('Parent / Guardian')
        self.verify_parent_completion()
        self.network_proof()
        self.result['status'] = 'passed'
        self.result['ok'] = True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--serial', required=True, help='Explicit adb device; no implicit phone selection')
    parser.add_argument('--reset-demo', action='store_true', help='Clear only the offline demonstration package before QA')
    args = parser.parse_args()
    runner = OfflineAndroid(args.serial)
    OUT.mkdir(parents=True, exist_ok=True)
    try:
        assert runner.adb('get-state').strip() == 'device', 'Chosen device is not authorised'
        if args.reset_demo:
            assert runner.adb('shell', 'pm', 'clear', PACKAGE).strip() == 'Success'
        runner.run_demo()
    except Exception as error:
        runner.result.update(status='failed', ok=False, failure=str(error), failureType=type(error).__name__)
        try:
            runner.screenshot('offline-failure')
        except Exception:
            pass
        raise
    finally:
        report = OUT / 'offline-android-check.json'
        report.write_text(json.dumps(runner.result, indent=2) + '\n')
        print(f'Offline Android evidence: {report}', flush=True)


if __name__ == '__main__':
    main()
