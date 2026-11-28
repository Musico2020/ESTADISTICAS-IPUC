// Piezas de Leaflet compartidas por los mapas. Solo se importa desde componentes que corren en el navegador.
import L from "leaflet";
import type { Polygon } from "geojson";

/** A partir de este acercamiento se ven las casas; más lejos, un punto pequeño por registro. */
export const ZOOM_CASAS = 17;

/** Mapa de calles y vista satelital, con un control para cambiar entre ellas. */
export function capasBase(mapa: L.Map) {
  const calles = L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", { maxZoom: 20, maxNativeZoom: 19, attribution: "&copy; OpenStreetMap" });
  const satelite = L.tileLayer("https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}", {
    maxZoom: 20, maxNativeZoom: 19, attribution: "Imágenes &copy; Esri, Maxar, Earthstar Geographics",
  });
  calles.addTo(mapa);
  L.control.layers({ "Mapa": calles, "Satélite": satelite }, undefined, { position: "topright" }).addTo(mapa);
  // Una clase en el contenedor esconde los puntos cuando ya se ven las casas (ver globals.css).
  const marcar = () => mapa.getContainer().classList.toggle("mapa-cerca", mapa.getZoom() >= ZOOM_CASAS);
  mapa.on("zoomend", marcar);
  marcar();
}

const oscurecer = (hex: string) => {
  const n = parseInt(hex.slice(1), 16);
  const c = (d: number) => Math.round(((n >> d) & 255) * 0.65).toString(16).padStart(2, "0");
  return `#${c(16)}${c(8)}${c(0)}`;
};

/**
 * Un registro en el mapa: el contorno de su casa pintado con el color del tipo y, para verlo de lejos,
 * un punto pequeño que se esconde al acercarse. Sin contorno (registros antiguos), solo el punto.
 */
export function registroEnMapa(p: { lat: number; lon: number; casa?: Polygon | null; ventana?: string }, color: string): L.Layer {
  const grupo = L.featureGroup();
  if (p.casa) {
    grupo.addLayer(L.geoJSON(p.casa, { style: { color: oscurecer(color), weight: 2, fillColor: color, fillOpacity: 0.75 } }));
    grupo.addLayer(L.circleMarker([p.lat, p.lon], { radius: 6, color: "#ffffff", weight: 2, fillColor: color, fillOpacity: 1, className: "punto-lejano" }));
  } else {
    grupo.addLayer(L.circleMarker([p.lat, p.lon], { radius: 8, color: "#ffffff", weight: 2, fillColor: color, fillOpacity: 0.95 }));
  }
  if (p.ventana) grupo.bindPopup(p.ventana);
  return grupo;
}
