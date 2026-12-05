import { useEffect, useRef, useState } from "react";
import {
  Map as LibreMap,
  Marker,
  Popup,
  NavigationControl,
  LngLatBounds,
  setWorkerUrl,
  type StyleSpecification,
} from "maplibre-gl";
import workerUrl from "maplibre-gl/dist/maplibre-gl-worker.mjs?worker&url";
import "maplibre-gl/dist/maplibre-gl.css";
import { MapPin, Moon, Sun, LocateFixed, Search, X } from "lucide-react";
import { useBackend } from "./api/context";
import type { Route } from "./model";
setWorkerUrl(workerUrl);
export function mapStylePath(theme: "dark" | "light") {
  return `/maps/style.json?theme=${theme}`;
}
export function validCoordinate(
  latitude: unknown,
  longitude: unknown,
): latitude is number {
  return (
    typeof latitude === "number" &&
    typeof longitude === "number" &&
    Number.isFinite(latitude) &&
    Number.isFinite(longitude) &&
    Math.abs(latitude) <= 90 &&
    Math.abs(longitude) <= 180
  );
}
function stopPosition(s: Route["stops"][number]): [number, number] | null {
  const [lat, lon] = s.location.split(",").map(Number);
  return validCoordinate(lat, lon) ? [lon, lat] : null;
}
export default function ConnectedMap({
  active,
  onSelect,
  pickerRoute,
  onPick,
}: {
  active?: string;
  onSelect?: (route: string) => void;
  pickerRoute?: Route;
  onPick?: (position: { latitude: number; longitude: number }) => void;
}) {
  const context = useBackend()!;
  const { state, api } = context;
  const host = useRef<HTMLDivElement>(null);
  const instance = useRef<LibreMap | null>(null);
  const markers = useRef<Marker[]>([]);
  const selectRef = useRef(onSelect);
  selectRef.current = onSelect;
  const pickRef = useRef(onPick);
  pickRef.current = onPick;
  const [theme, setTheme] = useState<"light" | "dark">(() =>
    window.matchMedia?.("(prefers-color-scheme: dark)").matches
      ? "dark"
      : "light",
  );
  const [routing, setRouting] = useState(false);
  const [routeError, setRouteError] = useState("");
  const [loaded, setLoaded] = useState(false);
  const [error, setError] = useState("");
  const [retry, setRetry] = useState(0);
  const [now,setNow]=useState(Date.now());
  useEffect(()=>{const timer=setInterval(()=>setNow(Date.now()),5000);return()=>clearInterval(timer);},[]);
  const routes = pickerRoute ? [pickerRoute] : state.routes;
  const chosen = routes.find((r) => r.id === active) ?? routes[0];
  const tracking = pickerRoute
    ? []
    : (state.remote?.workspace.tracking ?? []).filter((t: any) =>
        state.trips.some(
          (trip) =>
            trip.id === t.tripId && (!chosen || trip.route === chosen.id),
        ),
      ).map((sample:any)=>{const captured=sample.capturedAt?Date.parse(sample.capturedAt):NaN;const age=Number.isFinite(captured)?Math.max(0,Math.round((now-captured)/1000)):null;return {...sample,ageSeconds:age,stale:sample.stale||age===null||age>(state.remote?.workspace.config.locationStaleSeconds??30)};});
  const routeRef = useRef(routes);
  routeRef.current = routes;
  useEffect(() => {
    let disposed = false;
    setLoaded(false);
    setError("");
    let map: LibreMap | undefined;
    const initialise = async () => {
      try {
        const style = await api.request<StyleSpecification>(
          mapStylePath(theme),
        );
        if (disposed || !host.current) return;
        map = new LibreMap({
          container: host.current,
          style,
          center: [76.35, 10.0],
          zoom: 11,
          attributionControl: { compact: false },
          transformRequest: (url) => {
            // Never leak a bearer token to public vector tile/glyph providers.
            const owned = url.startsWith(api.base + "/");
            return {
              url,
              ...(owned && api.authorization
                ? { headers: { Authorization: api.authorization } }
                : {}),
            };
          },
        });
        instance.current = map;
        map.addControl(
          new NavigationControl({ visualizePitch: true }),
          "top-right",
        );
        map.on("load", () => {
          if (!disposed) setLoaded(true);
        });
        map.on("error", (e) => {
          if (!disposed)
            setError(
              e.error?.message
                ? `Map tiles could not be loaded. ${e.error.message}`
                : "Map tiles could not be loaded. Check your connection.",
            );
        });
        map.on("click", (e) =>
          pickRef.current?.({
            latitude: Number(e.lngLat.lat.toFixed(6)),
            longitude: Number(e.lngLat.lng.toFixed(6)),
          }),
        );
      } catch (e) {
        if (!disposed) setError((e as Error).message);
      }
    };
    void initialise();
    return () => {
      disposed = true;
      markers.current.forEach((m) => m.remove());
      markers.current = [];
      map?.remove();
      instance.current = null;
    };
  }, [api, theme, retry]);
  const fit = () => {
    const map = instance.current;
    if (!map) return;
    const positions = routes.flatMap((r) =>
      r.stops.map(stopPosition).filter((p): p is [number, number] => !!p),
    );
    if (positions.length) {
      const bounds = new LngLatBounds(positions[0], positions[0]);
      positions.forEach((p) => bounds.extend(p));
      map.fitBounds(bounds, { padding: 60, maxZoom: 15, duration: 500 });
    }
  };
  useEffect(() => {
    if (loaded) fit();
  }, [loaded, active, pickerRoute?.id]);
  useEffect(() => {
    const map = instance.current;
    if (!map || !loaded) return;
    markers.current.forEach((m) => m.remove());
    markers.current = [];
    for (const route of routes) {
      const sourceId = `route-${route.id}`;
      const layerId = `route-line-${route.id}`;
      if (map.getLayer(layerId)) map.removeLayer(layerId);
      if (map.getSource(sourceId)) map.removeSource(sourceId);
      // Only display an actual provider/server geometry. Stops are never passed off as road routing.
      if (
        route.geometry &&
        ["LineString", "MultiLineString"].includes(route.geometry.type)
      ) {
        map.addSource(sourceId, {
          type: "geojson",
          data: { type: "Feature", properties: {}, geometry: route.geometry },
        });
        map.addLayer({
          id: layerId,
          type: "line",
          source: sourceId,
          layout: { "line-cap": "round", "line-join": "round" },
          paint: {
            "line-color": route.id === chosen?.id ? "#e5ad00" : "#8a9690",
            "line-width": route.id === chosen?.id ? 6 : 3,
            "line-opacity": route.id === chosen?.id ? 1 : 0.5,
          },
        });
      }
      route.stops.forEach((stop, index) => {
        const position = stopPosition(stop);
        if (!position) return;
        const element = document.createElement("button");
        element.type = "button";
        element.className = `sarathy-stop ${route.id === chosen?.id ? "selected" : ""}`;
        element.textContent = String(index + 1);
        element.setAttribute(
          "aria-label",
          `${route.name}: stop ${index + 1}, ${stop.name}`,
        );
        element.addEventListener("click", (e) => {
          e.stopPropagation();
          selectRef.current?.(route.id);
        });
        const label = document.createElement("div");
        const title = document.createElement("strong");
        title.textContent = stop.name;
        const time = document.createElement("p");
        time.textContent = `${stop.time} · ${route.name}`;
        label.append(title, time);
        markers.current.push(
          new Marker({ element })
            .setLngLat(position)
            .setPopup(new Popup({ offset: 18 }).setDOMContent(label))
            .addTo(map),
        );
      });
    }
    for (const sample of tracking) {
      if (!validCoordinate(sample.latitude, sample.longitude)) continue;
      const trip = state.trips.find((t) => t.id === sample.tripId);
      const bus = state.buses.find((b) => b.id === trip?.bus);
      const element = document.createElement("div");
      element.className = `sarathy-bus ${sample.stale ? "stale" : ""}`;
      element.textContent = "▰";
      element.setAttribute("role", "img");
      element.setAttribute(
        "aria-label",
        `${bus?.reg ?? "Bus"} · ${sample.source === "demo" ? "Demo simulation" : "GPS"} · ${sample.stale ? "Last known position" : "Current position"}`,
      );
      const label = document.createElement("div");
      label.textContent = `${bus?.reg ?? "Bus"} · ${sample.source === "demo" ? "DEMO SIMULATION" : "Device GPS"} · ${sample.capturedAt ? new Date(sample.capturedAt).toLocaleString("en-IN") : "No capture time"} · accuracy ±${Math.round(sample.accuracy ?? 0)} m`;
      markers.current.push(
        new Marker({ element })
          .setLngLat([sample.longitude, sample.latitude])
          .setPopup(new Popup({ offset: 22 }).setDOMContent(label))
          .addTo(map),
      );
    }
  }, [loaded, state.remote?.serverTime, active, pickerRoute, now]);
  const hasStops = routes.some((r) => r.stops.some((s) => !!stopPosition(s)));
  return (
    <section
      className={`connected-map theme-${theme}`}
      aria-label={
        pickerRoute
          ? "Route stop position picker"
          : "School transport OpenStreetMap"
      }
    >
      <div ref={host} className="maplibre-host" />
      <div className="map-caption">
        <span className="map-provider-dot" />
        <strong>
          {pickerRoute
            ? "Select a stop position"
            : (chosen?.name ?? "School map")}
        </strong>
        <span>MapLibre · OpenStreetMap</span>
      </div>
      {!pickerRoute && chosen && state.remote?.user.role === "schoolAdmin" && (
        <div className="road-route-control">
          <button
            type="button"
            className="button secondary small"
            disabled={
              routing ||
              !state.remote.workspace.config.geoapifyConfigured ||
              chosen.stops.length < 2
            }
            title={
              state.remote.workspace.config.geoapifyConfigured
                ? "Calculate real road directions through these ordered stops"
                : "Geoapify server key is needed for road routing"
            }
            onClick={async () => {
              setRouting(true);
              setRouteError("");
              try {
                await api.request("/maps/route", {
                  method: "POST",
                  body: JSON.stringify({
                    waypoints: chosen.stops.map((s) => {
                      const p = stopPosition(s);
                      if (!p)
                        throw new Error(
                          "Every stop needs valid map coordinates.",
                        );
                      return { latitude: p[1], longitude: p[0] };
                    }),
                    mode: "bus",
                    saveRouteId: chosen.id,
                  }),
                });
                await context.refresh();
              } catch (e) {
                setRouteError((e as Error).message);
              } finally {
                setRouting(false);
              }
            }}
          >
            {routing ? "Calculating…" : "Calculate road route"}
          </button>
          {routeError && <span role="alert">{routeError}</span>}
        </div>
      )}
      <div className="sarathy-map-controls">
        <button
          type="button"
          title="Fit route stops"
          aria-label="Fit route stops"
          onClick={fit}
        >
          <LocateFixed size={18} />
        </button>
        <button
          type="button"
          aria-label={`Use ${theme === "light" ? "dark" : "light"} map`}
          onClick={() => setTheme(theme === "light" ? "dark" : "light")}
        >
          {theme === "light" ? <Moon size={18} /> : <Sun size={18} />}
        </button>
      </div>
      {!loaded && !error && (
        <div className="map-status" role="status">
          Loading OpenStreetMap…
        </div>
      )}
      {error && (
        <div className="map-status map-error" role="alert">
          {error}
          <button
            type="button"
            className="text-link"
            onClick={() => setRetry((r) => r + 1)}
          >
            Retry map
          </button>
        </div>
      )}
      {loaded && !hasStops && (
        <div className="map-status">
          No route coordinates yet. Add map positions to your stops.
        </div>
      )}
      {loaded && hasStops && !pickerRoute && (
        <div className="tracking-status">
          {tracking.length
            ? tracking.map((s: any) => (
                <span key={s.tripId} className={s.stale ? "stale" : ""}>
                  {s.source === "demo" ? "Demo simulation" : "Device GPS"} ·{" "}
                  {s.connection === "unavailable"
                    ? "No position received"
                    : s.stale
                      ? `Last known · ${s.ageSeconds ?? "?"} s old`
                      : `Updated ${s.ageSeconds ?? 0} s ago`}
                </span>
              ))
            : "No active GPS feed · stop positions shown"}
          {!chosen?.geometry && (
            <small>Stops only · road routing has not been calculated</small>
          )}
        </div>
      )}
      <a
        className="osm-attribution"
        href="https://www.openstreetmap.org/copyright"
        target="_blank"
        rel="noreferrer"
      >
        © OpenStreetMap contributors
      </a>
    </section>
  );
}
export function RouteMapEditor({
  route,
  onChange,
}: {
  route: Route;
  onChange: (stops: Route["stops"]) => void;
}) {
  const { api, state } = useBackend()!;
  const [selected, setSelected] = useState(0);
  const [q, setQ] = useState("");
  const [results, setResults] = useState<any[]>([]);
  const [error, setError] = useState("");
  const [busy, setBusy] = useState(false);
  const select = (latitude: number, longitude: number) =>
    onChange(
      route.stops.map((s, i) =>
        i === selected
          ? { ...s, latitude, longitude, location: `${latitude}, ${longitude}` }
          : s,
      ),
    );
  return (
    <div className="route-map-editor">
      <div className="route-pick-toolbar">
        <label>
          Place stop{" "}
          <select
            aria-label="Stop to position on map"
            value={Math.min(selected, route.stops.length - 1)}
            onChange={(e) => setSelected(Number(e.target.value))}
          >
            {route.stops.map((s, i) => (
              <option key={i} value={i}>
                {i + 1}. {s.name || "Untitled stop"}
              </option>
            ))}
          </select>
        </label>
        <span>
          <MapPin size={16} /> Click the map to set its coordinates
        </span>
      </div>
      <ConnectedMap
        pickerRoute={route}
        active={route.id}
        onPick={(p) => select(p.latitude, p.longitude)}
      />
      <div className="place-search">
        <input
          aria-label="Find a place"
          placeholder="Search a place with Geoapify"
          value={q}
          onChange={(e) => setQ(e.target.value)}
        />
        <button
          className="button secondary"
          type="button"
          disabled={
            busy ||
            q.trim().length < 3 ||
            !state.remote?.workspace.config.geoapifyConfigured
          }
          onClick={async () => {
            setBusy(true);
            setError("");
            try {
              const response = await api.search(q.trim());
              setResults(response.features ?? response.results ?? []);
            } catch (e) {
              setError((e as Error).message);
            } finally {
              setBusy(false);
            }
          }}
        >
          <Search size={17} />
          {busy ? "Searching…" : "Find place"}
        </button>
      </div>
      {!state.remote?.workspace.config.geoapifyConfigured && (
        <p className="muted small-text">
          Geoapify search requires a server API key. You can choose precise stop
          positions directly on the map.
        </p>
      )}
      {error && (
        <p className="form-error" role="alert">
          {error}
        </p>
      )}
      {results.length > 0 && (
        <div className="place-results">
          {results.map((result, i) => {
            const p = result.properties ?? result;
            return (
              <button
                key={i}
                type="button"
                onClick={() => {
                  const coords = result.geometry?.coordinates;
                  select(p.lat ?? coords?.[1], p.lon ?? coords?.[0]);
                  setResults([]);
                }}
              >
                <MapPin size={16} />
                {p.formatted ?? p.name ?? p.address_line1}
              </button>
            );
          })}
          <button type="button" onClick={() => setResults([])}>
            <X size={14} />
            Close results
          </button>
        </div>
      )}
    </div>
  );
}
