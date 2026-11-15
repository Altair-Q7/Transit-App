#!/usr/bin/env python3
"""Publish a temporary, explicitly simulated trip on the seeded sample fleet.

Run with Python 3.10+ from any computer; no third-party packages are required.
This is a manual testing tool. The server never starts simulated trips itself.
"""
import argparse
from datetime import datetime, timezone
import getpass
import json
import math
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid


def arguments():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--api", default="http://localhost:8000/api/v1",
                        help="API URL, including /api/v1 (default: local backend)")
    parser.add_argument("--crew", choices=("9999000001", "9999000002"), default="9999000001")
    parser.add_argument("--seconds", type=float, default=300,
                        help="Total playback duration; default: 300 seconds")
    parser.add_argument("--interval", type=float, default=3,
                        help="Seconds between positions; default: 3")
    args = parser.parse_args()
    url = urllib.parse.urlsplit(args.api)
    if url.scheme not in ("http", "https") or not url.hostname or url.username or url.password or url.query or url.fragment:
        parser.error("--api must be an HTTP(S) URL without credentials, query or fragment")
    if url.scheme != "https" and url.hostname not in ("localhost", "127.0.0.1", "::1"):
        parser.error("Use HTTPS for a hosted backend; HTTP is allowed only on localhost")
    if not math.isfinite(args.seconds) or args.seconds <= 0:
        parser.error("--seconds must be a finite number greater than zero")
    if not math.isfinite(args.interval) or not 1 <= args.interval <= 10:
        parser.error("--interval must be between 1 and 10 seconds")
    return args


class Api:
    def __init__(self, url):
        self.url = url.rstrip("/")
        self.token = None

    def request(self, method, path, payload=None):
        headers = {"Accept": "application/json"}
        if self.token:
            headers["Authorization"] = "Bearer " + self.token
        if payload is not None:
            headers["Content-Type"] = "application/json"
        request = urllib.request.Request(
            self.url + path,
            data=json.dumps(payload).encode() if payload is not None else None,
            headers=headers, method=method,
        )
        try:
            with urllib.request.urlopen(request, timeout=90) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            try:
                detail = json.load(error).get("detail", "Request failed")
            except (ValueError, AttributeError):
                detail = "Request failed"
            raise RuntimeError(f"{method} {path}: HTTP {error.code}: {detail}") from None


def distance(a, b):
    """Approximate segment length in kilometres, for constant-speed playback."""
    return math.hypot((b[0] - a[0]) * 111.32 * math.cos(math.radians((a[1] + b[1]) / 2)),
                      (b[1] - a[1]) * 111.32)


def point_at(points, lengths, fraction):
    remaining = sum(lengths) * fraction
    for a, b, length in zip(points, points[1:], lengths):
        if remaining <= length and length > 0:
            part = remaining / length
            return [a[0] + (b[0] - a[0]) * part, a[1] + (b[1] - a[1]) * part]
        remaining -= length
    return points[-1]


def main():
    args = arguments()
    api = Api(args.api)
    if not api.request("GET", "/public/config")["demo_mode"]:
        raise RuntimeError("This tool requires an explicitly enabled demo environment")
    password = os.environ.get("SARATHY_DEMO_PASSWORD") or getpass.getpass("Demo account password: ")
    api.token = api.request("POST", "/auth/crew/login", {"phone": args.crew, "password": password})["access_token"]
    fleet = api.request("GET", "/crew/assignments")
    if fleet["active_trip"]:
        raise RuntimeError("This crew member already has an active trip. End it in the app first.")
    index = 0 if args.crew.endswith("1") else 1
    registration = f"DEMO-0{index + 1}"
    bus = next((bus for bus in fleet["buses"] if bus["registration_number"] == registration), None)
    routes = sorted((route for route in fleet["routes"] if route["is_sample"]), key=lambda route: route["id"])
    if not bus or len(routes) < index + 1:
        raise RuntimeError("The seeded sample bus or route is unavailable. No trip was started.")
    route = routes[index]
    points = route["shape"] or [[stop["longitude"], stop["latitude"]] for stop in route["stops"]]
    lengths = [distance(a, b) for a, b in zip(points, points[1:])]
    if len(points) < 2 or not sum(lengths):
        raise RuntimeError("The sample route has no usable path")
    speed = min(200, sum(lengths) / args.seconds * 3600)
    print(f"SIMULATED GPS: {registration} · {route['name']}", flush=True)
    print("Open the passenger map in another session. Ctrl+C ends this test trip.", flush=True)
    trip = api.request("POST", "/trips/start", {"bus_id": bus["id"], "route_id": route["id"]})
    try:
        started = time.monotonic()
        while True:
            fraction = min(1, (time.monotonic() - started) / args.seconds)
            longitude, latitude = point_at(points, lengths, fraction)
            api.request("POST", "/trips/ping", {
                "trip_id": trip["id"], "latitude": latitude, "longitude": longitude,
                "speed_kmh": round(speed, 1), "captured_at": datetime.now(timezone.utc).isoformat(),
                "event_id": "demo-" + uuid.uuid4().hex,
            })
            print(f"Trip {trip['id']}: {fraction:.0%} of sample route", flush=True)
            if fraction >= 1:
                break
            time.sleep(min(args.interval, args.seconds * (1 - fraction)))
    finally:
        try:
            api.request("POST", f"/trips/end/{trip['id']}")
            print("Sample trip ended; public live position removed.", flush=True)
        except (OSError, RuntimeError) as error:
            raise RuntimeError(
                f"Could not end trip {trip['id']}: {error}. "
                "Sign in as this crew member and end it in the app."
            ) from None


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("Playback stopped.")
    except (OSError, RuntimeError, ValueError) as error:
        print(f"Playback failed: {error}", file=sys.stderr)
        sys.exit(1)
