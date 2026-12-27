/** Connected map code is deliberately excluded from the standalone offline build. */
export default function OfflineConnectedMap() {
  return <div className="map-status" role="status">Use the connected application for live street maps. The offline demo uses its bundled illustrative route map.</div>;
}
