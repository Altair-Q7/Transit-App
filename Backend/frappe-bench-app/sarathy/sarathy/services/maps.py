from pathlib import Path
from copy import deepcopy
import json, requests
import frappe
from .store import *

TEMPLATE = json.loads(
    (
        Path(__file__).resolve().parents[1] / "resources/openfreemap-liberty.json"
    ).read_text()
)


def style(theme="dark"):
    if theme not in {"dark", "light"}:
        fail(422, "Use a dark or light map theme.")
    result = deepcopy(TEMPLATE)
    dark = theme == "dark"
    p = {
        "land": "#1f232b" if dark else "#f4f3ef",
        "water": "#172f40" if dark else "#c4e0eb",
        "green": "#253a32" if dark else "#dce6d8",
        "building": "#343a44" if dark else "#e0ddd5",
        "road": "#52565d" if dark else "#ffffff",
        "text": "#e9edf3" if dark else "#26313a",
        "halo": "#242932" if dark else "#ffffff",
    }
    result["name"] = "Sarathy Night" if dark else "Sarathy Day"
    result["metadata"] = {
        **result.get("metadata", {}),
        "sarathy:theme": theme,
        "sarathy:provider": "OpenFreeMap / OpenMapTiles / OpenStreetMap",
    }
    for l in result["layers"]:
        ident = l["id"].lower()
        paint = l.setdefault("paint", {})
        if l["type"] == "background":
            paint["background-color"] = p["land"]
        elif l["type"] == "fill":
            paint["fill-color"] = (
                p["water"]
                if "water" in ident
                else p["green"]
                if any(
                    x in ident
                    for x in ["park", "wood", "grass", "landcover", "landuse"]
                )
                else p["building"]
                if "building" in ident
                else p["land"]
            )
        elif l["type"] == "line" and any(
            x in ident for x in ["road", "highway", "motorway", "tunnel", "bridge"]
        ):
            paint["line-color"] = "#b49a46" if "motorway" in ident else p["road"]
        elif l["type"] == "symbol" and "text-field" in l.get("layout", {}):
            paint.update(
                {
                    "text-color": p["text"],
                    "text-halo-color": p["halo"],
                    "text-halo-width": 1.2,
                }
            )
    return result


def config():
    return {
        "provider": "OpenFreeMap",
        "renderer": "MapLibre",
        "data": "OpenStreetMap",
        "geoapifyConfigured": bool(frappe.conf.get("geoapify_api_key")),
        "routingAvailable": bool(frappe.conf.get("geoapify_api_key")),
        "geocodingAvailable": bool(frappe.conf.get("geoapify_api_key")),
        "attribution": "© OpenStreetMap contributors · OpenMapTiles · OpenFreeMap",
        "attributionUrl": "https://www.openstreetmap.org/copyright",
    }


def provider(path, params):
    key = frappe.conf.get("geoapify_api_key")
    if not key:
        fail(
            503,
            "Geoapify is not configured. Street maps work; address search and road routing require a provider key.",
        )
    try:
        r = requests.get(
            "https://api.geoapify.com/" + path,
            params={**params, "apiKey": key},
            timeout=(5, 12),
        )
        if r.status_code == 429:
            fail(503, "Map provider quota is temporarily exhausted.")
        if r.status_code != 200:
            fail(502, "The map provider could not complete this request.")
        return r.json()
    except (requests.RequestException, ValueError):
        fail(503, "The map provider is temporarily unavailable.")


def search(actor, q):
    if not isinstance(q, str) or not 3 <= len(q) <= 200:
        fail(422, "Enter between 3 and 200 search characters.")
    from .identity import _throttle

    _throttle("map-search", actor.user_id, 60, 60)
    data = provider(
        "v1/geocode/search",
        {"text": q, "format": "geojson", "limit": 6, "filter": "countrycode:in"},
    )
    return {
        "results": [
            {
                "id": f["properties"].get("place_id", ""),
                "label": f["properties"].get("formatted", ""),
                "latitude": f["geometry"]["coordinates"][1],
                "longitude": f["geometry"]["coordinates"][0],
            }
            for f in data.get("features", [])
        ],
        "provider": "Geoapify",
    }


def routing(actor, body):
    clean(body, "waypoints", "mode", "saveRouteId")
    points = body.get("waypoints", [])
    if (
        body.get("mode", "bus") != "bus"
        or not isinstance(points, list)
        or not 2 <= len(points) <= 30
    ):
        fail(422, "Provide 2 to 30 ordered school bus waypoints.")
    for p in points:
        clean(p, "latitude", "longitude")
        for k, limit in [("latitude", 90), ("longitude", 180)]:
            if (
                type(p.get(k)) not in {int, float}
                or not math.isfinite(p[k])
                or abs(p[k]) > limit
            ):
                fail(422, "Enter valid waypoint coordinates.")
    from .identity import _throttle

    _throttle("map-routing", actor.user_id, 20, 60)
    data = provider(
        "v1/routing",
        {
            "waypoints": "|".join(f"{p['latitude']},{p['longitude']}" for p in points),
            "mode": "bus",
            "format": "geojson",
        },
    )
    if not data.get("features"):
        fail(422, "No road route was found for these stops.")
    f = data["features"][0]
    props = f.get("properties", {})
    result = {
        "geometry": f["geometry"],
        "distanceMetres": props.get("distance"),
        "durationSeconds": props.get("time"),
        "provider": "Geoapify",
        "kind": "road",
        "trafficAware": False,
        "attribution": "Powered by Geoapify | © OpenStreetMap contributors",
    }
    if body.get("saveRouteId"):
        require(actor, "schoolAdmin")
        frappe.db.sql(
            "SELECT name FROM `tabSarathy School` WHERE name=%s FOR UPDATE",
            (actor.school_id,),
        )
        r = scoped("Route", body["saveRouteId"], actor)
        if any(
            t.route == r.name and t.status in ACTIVE
            for t in rows("Trip", actor.school_id)
        ):
            fail(409, "Do not change route geometry during an active trip.")
        expected = [(round(s.latitude, 6), round(s.longitude, 6)) for s in r.stops]
        actual = [(round(p["latitude"], 6), round(p["longitude"], 6)) for p in points]
        if expected != actual:
            fail(
                409, "Route stops changed. Calculate directions for the current stops."
            )
        r.geometry_json = dumps(result["geometry"])
        r.distance = f"{props.get('distance', 0) / 1000:.1f} km"
        save(r)
        s = school(actor)
        s.revision += 1
        save(s)
        audit(
            actor,
            "Road route calculated",
            r.name,
            "Geoapify bus mode; no live traffic estimate.",
        )
        frappe.db.commit()
    return result
