"use client";
import { useEffect, useRef } from "react";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import { colorManzana } from "@/lib/mapa/avance";
import { COLOR_CAPA, type Capas } from "@/lib/mapa/capas";
import { capasBase, registroEnMapa } from "@/lib/mapa/leaflet";
import type { Polygon } from "geojson";
import type { EstadoManzana, Manzana, Sector, Zona } from "@/lib/tipos";

export type PuntoMapa = { id: string; lat: number; lon: number; ventana: string; casa?: Polygon | null };
export type VistaManzanas = "avance" | "zona";

type Props = {
  zonas: Zona[]; sectores: Sector[]; manzanas: Manzana[]; estados: EstadoManzana[];
  cultos: PuntoMapa[]; vis: PuntoMapa[]; amigos: PuntoMapa[]; capas: Capas; vista?: VistaManzanas;
  ventanaManzana: (m: Manzana, e: EstadoManzana | undefined) => string;
};

export default function MapaInteractivo({ zonas, sectores, manzanas, estados, cultos, vis, amigos, capas, vista = "avance", ventanaManzana }: Props) {
  const contenedor = useRef<HTMLDivElement>(null);
  const mapa = useRef<L.Map | null>(null);
  const capa = useRef<L.LayerGroup | null>(null);
  const encuadre = useRef("");

  useEffect(() => {
    if (mapa.current || !contenedor.current) return;
    // Vista inicial en el Barrio Dangond: Leaflet no dibuja puntos antes de tener una vista.
    mapa.current = L.map(contenedor.current).setView([10.4625, -73.2585], 15);
    // Si el contenedor cambia de tamaño después de crear el mapa (letra, menú, paneles), Leaflet debe recalcular o deja cuadros grises.
    const tamano = new ResizeObserver(() => mapa.current?.invalidateSize({ animate: false }));
    tamano.observe(contenedor.current);
    capasBase(mapa.current);
    capa.current = L.layerGroup().addTo(mapa.current);
    return () => { tamano.disconnect(); mapa.current?.remove(); mapa.current = null; encuadre.current = ""; };
  }, []);

  useEffect(() => {
    if (!mapa.current || !capa.current) return;
    const destino = capa.current;
    destino.clearLayers();
    const ids = new Set(zonas.map((z) => z.id));
    if (capas.manzanas) {
      const porId = new Map(estados.map((e) => [e.manzana_id, e]));
      const colorZona = new Map(zonas.map((z) => [z.id, z.color_borde]));
      for (const m of manzanas) {
        if (!m.activa || !ids.has(m.zona_id)) continue;
        const e = porId.get(m.id);
        // Vista "zona": cada manzana con el color de su zona; vista "avance": verde alcanzada, rojo sin predicar.
        const relleno = vista === "zona" ? colorZona.get(m.zona_id) ?? "#64748b" : colorManzana(!!e);
        destino.addLayer(L.geoJSON(m.geometria, { style: { color: vista === "zona" ? relleno : "#475569", weight: 1, fillColor: relleno, fillOpacity: vista === "zona" ? 0.45 : 0.38 } }).bindPopup(ventanaManzana(m, e)));
      }
    }
    if (capas.bordes) {
      for (const z of zonas) destino.addLayer(L.geoJSON(z.geometria, { interactive: false, style: { color: z.color_borde, weight: 2, dashArray: "6 4", fill: false } }));
      for (const s of sectores) destino.addLayer(L.geoJSON(s.geometria, { interactive: false, style: { color: s.color_borde, weight: 5, fill: false } }));
    }
    // Cada registro se dibuja con el contorno de su casa.
    const puntos = (lista: PuntoMapa[], color: string) => { for (const p of lista) destino.addLayer(registroEnMapa(p, color)); };
    if (capas.cultos) puntos(cultos, COLOR_CAPA.cultos);
    if (capas.vis) puntos(vis, COLOR_CAPA.vis);
    if (capas.amigos) puntos(amigos, COLOR_CAPA.amigos);

    // Encuadra al cambiar el sector o la zona filtrados, no en cada punto nuevo.
    const clave = zonas.map((z) => z.id).join(",");
    if (clave && clave !== encuadre.current) {
      // El recuadro puede haber cambiado de tamaño (celular, panel), y el encuadre se calcula con ese tamaño.
      mapa.current.invalidateSize();
      mapa.current.fitBounds(L.featureGroup(zonas.map((z) => L.geoJSON(z.geometria))).getBounds(), { animate: false, padding: [12, 12] });
      encuadre.current = clave;
    }
  }, [zonas, sectores, manzanas, estados, cultos, vis, amigos, capas, vista, ventanaManzana]);

  return <div ref={contenedor} className="mapa mapa-grande" role="application" aria-label="Mapa interactivo" />;
}
