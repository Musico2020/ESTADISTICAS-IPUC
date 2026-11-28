"use client";
import { useEffect, useRef } from "react";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import type { Polygon } from "geojson";
import { capasBase, registroEnMapa } from "@/lib/mapa/leaflet";
import type { Sector, Zona } from "@/lib/tipos";

export type Punto = { id: string; lat: number; lon: number; color: string; ventana: string; casa?: Polygon | null };

type Props = {
  zonas: Zona[];
  sectores?: Sector[];
  puntos?: Punto[];
  // Casa que se está registrando; con alElegir, tocar el mapa la mueve.
  marcador?: { lat: number; lon: number } | null;
  // Contorno de la casa detectada en el punto del marcador.
  casa?: Polygon | null;
  alElegir?: (lat: number, lon: number) => void;
};

export default function MapaPuntos({ zonas, sectores = [], puntos = [], marcador, casa, alElegir }: Props) {
  const contenedor = useRef<HTMLDivElement>(null);
  const mapa = useRef<L.Map | null>(null);
  const capa = useRef<L.LayerGroup | null>(null);
  const encuadrado = useRef(false);
  const elegir = useRef(alElegir);
  useEffect(() => { elegir.current = alElegir; }, [alElegir]);

  useEffect(() => {
    if (mapa.current || !contenedor.current) return;
    // Vista inicial en el Barrio Dangond: Leaflet no puede dibujar puntos antes de tener una vista,
    // y los puntos pueden llegar antes que las zonas con las que se encuadra el mapa.
    mapa.current = L.map(contenedor.current).setView([10.4625, -73.2585], 15);
    // Si el contenedor cambia de tamaño después de crear el mapa (letra, menú, paneles), Leaflet debe recalcular o deja cuadros grises.
    const tamano = new ResizeObserver(() => mapa.current?.invalidateSize({ animate: false }));
    tamano.observe(contenedor.current);
    capasBase(mapa.current);
    capa.current = L.layerGroup().addTo(mapa.current);
    mapa.current.on("click", (e: L.LeafletMouseEvent) => elegir.current?.(e.latlng.lat, e.latlng.lng));
    return () => { tamano.disconnect(); mapa.current?.remove(); mapa.current = null; encuadrado.current = false; };
  }, []);

  useEffect(() => {
    if (!mapa.current || !capa.current) return;
    const destino = capa.current;
    destino.clearLayers();
    const bordes = L.featureGroup(zonas.map((z) => L.geoJSON(z.geometria, {
      interactive: false, style: { color: z.color_borde, weight: 2, dashArray: "6 4", fill: true, fillOpacity: 0.04 },
    })));
    destino.addLayer(bordes);
    for (const s of sectores) destino.addLayer(L.geoJSON(s.geometria, { interactive: false, style: { color: s.color_borde, weight: 4, fill: false } }));
    for (const p of puntos) destino.addLayer(registroEnMapa(p, p.color));
    if (marcador) destino.addLayer(registroEnMapa({ ...marcador, casa }, "#16a34a"));
    if (!encuadrado.current && zonas.length) { mapa.current.fitBounds(bordes.getBounds(), { animate: false }); encuadrado.current = true; }
  }, [zonas, sectores, puntos, marcador, casa]);

  // Al tomar la ubicación con el GPS, el mapa se acerca a la casa. Sin animación: si la página cambia
  // a mitad del zoom, Leaflet falla al terminarlo sobre un mapa que ya no existe.
  useEffect(() => {
    if (marcador && mapa.current) mapa.current.setView([marcador.lat, marcador.lon], Math.max(mapa.current.getZoom(), 18), { animate: false });
  }, [marcador]);

  return <div ref={contenedor} className="mapa" role="application" aria-label="Mapa de cultos" />;
}
