#!/usr/bin/env python3
"""Serve the prepared demo locally. Python 3 only; no npm or Flutter at launch."""
from functools import partial
from http.client import HTTPConnection
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit, unquote
import argparse
import json
import mimetypes
import subprocess
import sys
import threading
import webbrowser

HERE = Path(__file__).resolve().parent
BACKEND = ('127.0.0.1', 8001)
API_PATHS = {
    '/api/method/sarathy.api.dispatch',
    '/api/method/sarathy.api.download_document',
    '/api/method/sarathy.api.upload_document',
}
MAX_BODY = 12 * 1024 * 1024
ERP_PROCESS = None
ERP_LOCK = threading.Lock()


def backend_ready():
    connection = HTTPConnection(*BACKEND, timeout=3)
    try:
        connection.request('POST', '/api/method/sarathy.api.dispatch',
                           body=json.dumps({'path': '/healthz', 'method': 'GET', 'body': {}}),
                           headers={'Content-Type': 'application/json'})
        response = connection.getresponse()
        value = json.loads(response.read(4096)).get('message', {})
        return response.status == 200 and value.get('service') == 'Sarathy' \
            and value.get('backend') == 'Frappe + ERPNext' and value.get('status') == 'ok'
    except (OSError, ValueError, AttributeError):
        return False
    finally:
        connection.close()


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, mode, **kwargs):
        self.mode = mode
        super().__init__(*args, directory=str(HERE), **kwargs)

    def log_message(self, fmt, *args):
        # Never log tokens, credentials, request bodies or query strings.
        pass

    def allowed(self, mutation=False):
        expected = f'127.0.0.1:{self.server.server_port}'
        if self.headers.get('Host') != expected:
            self.send_error(403, 'Open the 127.0.0.1 address printed by the launcher.')
            return False
        if mutation and self.headers.get('Origin') not in (None, f'http://{expected}'):
            self.send_error(403, 'Use the local demo page.')
            return False
        return True

    def reply(self, body, content_type='application/json', status=200):
        self.send_response(status)
        self.send_header('Content-Type', content_type)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.send_header('X-Content-Type-Options', 'nosniff')
        self.end_headers()
        if self.command != 'HEAD':
            self.wfile.write(body)

    def json_reply(self, value, status=200):
        self.reply(json.dumps(value).encode(), status=status)

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        if not self.allowed():
            return
        route = unquote(urlsplit(self.path).path)
        if self.mode == 'connected' and route in API_PATHS:
            return self.proxy()
        if route == '/_demo/status':
            return self.json_reply({
                'application': 'sarathy-local-demo',
                'erpnextReady': backend_ready(),
                'erpnextStarting': ERP_PROCESS is not None and ERP_PROCESS.poll() is None,
            })
        if route == '/start':
            return self.reply((HERE / 'portal.html').read_bytes(), 'text/html; charset=utf-8')
        if route == '/android/sarathy-demo.apk':
            return self.serve_file(HERE / 'android/sarathy-offline-demo-1.3.0.apk')
        root = HERE / ('offline-web' if self.mode == 'offline' else 'desktop-admin')
        if not (root / 'index.html').exists():
            return self.reply(b'Demo web files are missing. See demo/README.md to prepare or download them.',
                              'text/plain; charset=utf-8', 503)
        target = (root / route.lstrip('/')).resolve()
        if not target.is_relative_to(root.resolve()):
            return self.send_error(403)
        if target.is_dir():
            target = target / 'index.html'
        # SPA fallback is navigation only: missing assets must stay 404.
        if not target.is_file() and '.' not in Path(route).name:
            target = root / 'index.html'
        self.serve_file(target)

    def serve_file(self, target):
        if not target.is_file():
            return self.send_error(404)
        mime = mimetypes.guess_type(target.name)[0] or 'application/octet-stream'
        if target.suffix == '.apk':
            mime = 'application/vnd.android.package-archive'
        self.reply(target.read_bytes(), mime)

    def do_POST(self):
        global ERP_PROCESS
        if not self.allowed(mutation=True):
            return
        route = urlsplit(self.path).path
        if self.mode == 'connected' and route in API_PATHS:
            return self.proxy()
        if self.mode == 'offline' and route == '/_demo/start-erpnext':
            if backend_ready():
                return self.json_reply({'message': 'ERPNext is already ready.'})
            with ERP_LOCK:
                if ERP_PROCESS is None or ERP_PROCESS.poll() is not None:
                    helper = HERE / 'erpnext/start.py'
                    runtime = HERE / 'runtime'
                    runtime.mkdir(mode=0o700, exist_ok=True)
                    log_path = runtime / 'erpnext-start.log'
                    log_path.touch(mode=0o600, exist_ok=True)
                    with log_path.open('ab') as log:
                        ERP_PROCESS = subprocess.Popen([sys.executable, str(helper), '--no-open'],
                                                       stdout=log, stderr=log)
            return self.json_reply({'message': 'Starting ERPNext. Status updates here automatically.'}, 202)
        self.send_error(404)

    def proxy(self):
        connection = HTTPConnection(*BACKEND, timeout=60)
        try:
            length = int(self.headers.get('Content-Length', '0'))
            if length < 0 or length > MAX_BODY:
                return self.send_error(413)
            body = self.rfile.read(length) if length else None
            headers = {key: self.headers[key] for key in ('Content-Type', 'Authorization')
                       if self.headers.get(key)}
            connection.request(self.command, self.path, body=body, headers=headers)
            response = connection.getresponse()
            data = response.read(MAX_BODY + 1)
            if len(data) > MAX_BODY:
                return self.send_error(502, 'Response exceeds the demo download limit.')
            self.reply(data, response.getheader('Content-Type', 'application/json'), response.status)
        except (OSError, ValueError):
            self.json_reply({'detail': 'ERPNext is unavailable. Open the demo launcher and start ERPNext.'}, 503)
        finally:
            connection.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--no-browser', action='store_true')
    args = parser.parse_args()
    servers = []
    try:
        for port, mode in [(8765, 'offline'), (8766, 'connected')]:
            servers.append(ThreadingHTTPServer(('127.0.0.1', port), partial(Handler, mode=mode)))
    except OSError as error:
        for server in servers:
            server.server_close()
        print(f'Cannot start: {error}. If already running, open http://127.0.0.1:8765/start')
        return 1
    for server in servers:
        threading.Thread(target=server.serve_forever, daemon=True).start()
    print('Sarathy demo: http://127.0.0.1:8765/start', flush=True)
    print('Keep this window open. Ctrl+C stops only the demo web launcher.', flush=True)
    if not args.no_browser:
        webbrowser.open('http://127.0.0.1:8765/start')
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        pass
    finally:
        for server in servers:
            server.shutdown()
            server.server_close()
    return 0


if __name__ == '__main__':
    sys.exit(main())
