"use client";
import { useEffect, useState } from "react";
import type { Polygon } from "geojson";
import { crearClienteNavegador } from "@/lib/supabase/cliente";

export type CasaDetectada = { geometria: Polygon; fuente: "microsoft" | "osm" | "recortada" | "estimada" };

export const TEXTO_FUENTE: Record<CasaDetectada["fuente"], string> = {
  microsoft: "Casa detectada en la imagen satelital",
  osm: "Casa detectada en el mapa",
  recortada: "Casa detectada en la imagen satelital (lote de la casa)",
  estimada: "No hay casa dibujada aquí: se marca el lote aproximado",
};

/**
 * La casa que la base de datos detecta en el punto marcado, para mostrarla antes de guardar.
 * Al guardar, la base de datos la vuelve a calcular con el mismo procedimiento (casa_en).
 */
export function useCasa(punto: { lat: number; lon: number } | null): CasaDetectada | null {
  const [casa, setCasa] = useState<{ clave: string; valor: CasaDetectada } | null>(null);
  const clave = punto ? `${punto.lat},${punto.lon}` : "";
  useEffect(() => {
    if (!punto) return;
    let vigente = true;
    void crearClienteNavegador().rpc("casa_en", { p_lat: punto.lat, p_lon: punto.lon }).then(({ data }) => {
      if (vigente && data) setCasa({ clave: `${punto.lat},${punto.lon}`, valor: data as CasaDetectada });
    });
    return () => { vigente = false; };
    // eslint-disable-next-line react-hooks/exhaustive-deps -- se recalcula solo cuando cambia el punto
  }, [clave]);
  return casa && casa.clave === clave ? casa.valor : null;
}
