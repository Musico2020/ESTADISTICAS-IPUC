"use client";
import { useEffect, useRef } from "react";
import { AlertCircle, CheckCircle2, Crosshair, Home } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import { Falta } from "@/components/ui/Controles";
import { useGps } from "@/lib/gps";
import { TEXTO_FUENTE, useCasa } from "@/lib/mapa/casa";
import type { Sector, Zona } from "@/lib/tipos";

/**
 * Mapa para marcar la casa, con GPS y la casa que detecta la base de datos.
 * La respuesta del GPS tarda: solo se aplica si el formulario sigue ahí y no cambiaron el punto ni [zonaId] desde que se pidió.
 */
export default function UbicacionCasa({ zonas, sectores, marcador, precision, error, aviso, zonaId, alUbicar }: {
  zonas: Zona[]; sectores: Sector[]; marcador: { lat: number; lon: number } | null; precision?: number | null;
  error?: string; aviso?: string; zonaId?: string; alUbicar: (lat: number, lon: number, precision: number | null) => void;
}) {
  const gps = useGps();
  const casa = useCasa(marcador);
  const clave = `${marcador?.lat},${marcador?.lon},${zonaId}`;
  // Lo último que se pintó; null cuando el formulario ya no está. Así la respuesta usa la zona de ahora, no la de cuando se tocó.
  const actual = useRef<{ clave: string; alUbicar: typeof alUbicar } | null>(null);
  useEffect(() => {
    actual.current = { clave, alUbicar };
    return () => { actual.current = null; };
  });
  function usarGps() {
    const alPedir = clave;
    gps.pedir((p) => { if (actual.current?.clave === alPedir) actual.current.alUbicar(p.lat, p.lon, p.precision); });
  }
  return (
    <div className="campo">
      <div className="ubicacion">
        <MapaPuntosDinamico zonas={zonas} sectores={sectores} marcador={marcador} casa={casa?.geometria} alElegir={(lat, lon) => alUbicar(lat, lon, null)} />
        <button type="button" className="boton secundario" data-foco onClick={usarGps} disabled={gps.buscando}>
          <Crosshair size={18} /><span>{gps.buscando ? "Buscando ubicación..." : "Usar mi ubicación"}</span>
        </button>
      </div>
      <p className="tenue ubicacion-estado" aria-live="polite">
        {!marcador ? "Toque el mapa para marcar la casa."
          : casa ? <><Home size={15} /> {TEXTO_FUENTE[casa.fuente]}</>
          : <><CheckCircle2 size={15} /> Casa marcada</>}
        {marcador && precision ? ` (precisión ${precision} m)` : ""}
      </p>
      {aviso && <p className="aviso" role="status"><AlertCircle size={18} /><span>{aviso}</span></p>}
      {gps.error && <span className="error" role="alert">{gps.error}</span>}
      <Falta>{error}</Falta>
    </div>
  );
}
