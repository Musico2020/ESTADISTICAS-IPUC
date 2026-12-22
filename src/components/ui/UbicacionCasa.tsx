"use client";
import { AlertCircle, CheckCircle2, Crosshair, Home } from "lucide-react";
import MapaPuntosDinamico from "@/components/MapaPuntosDinamico";
import { Falta } from "@/components/ui/Controles";
import { useGps } from "@/lib/gps";
import { TEXTO_FUENTE, useCasa } from "@/lib/mapa/casa";
import type { Sector, Zona } from "@/lib/tipos";

/** Mapa para marcar la casa, con GPS y la casa que detecta la base de datos. */
export default function UbicacionCasa({ zonas, sectores, marcador, precision, error, aviso, alUbicar }: {
  zonas: Zona[]; sectores: Sector[]; marcador: { lat: number; lon: number } | null; precision?: number | null;
  error?: string; aviso?: string; alUbicar: (lat: number, lon: number, precision: number | null) => void;
}) {
  const gps = useGps();
  const casa = useCasa(marcador);
  return (
    <div className="campo">
      <div className="ubicacion">
        <MapaPuntosDinamico zonas={zonas} sectores={sectores} marcador={marcador} casa={casa?.geometria} alElegir={(lat, lon) => alUbicar(lat, lon, null)} />
        <button type="button" className="boton secundario" onClick={() => gps.pedir((p) => alUbicar(p.lat, p.lon, p.precision))} disabled={gps.buscando}>
          <Crosshair size={18} /><span>{gps.buscando ? "Buscando ubicación..." : "Usar mi ubicación"}</span>
        </button>
      </div>
      <p className="tenue ubicacion-estado" aria-live="polite">
        {!marcador ? "Toque el mapa para marcar la casa."
          : casa ? <><Home size={15} /> {TEXTO_FUENTE[casa.fuente]}{precision ? ` (precisión ${precision} m)` : ""}</>
          : <><CheckCircle2 size={15} /> Casa marcada</>}
      </p>
      {aviso && <p className="aviso" role="status"><AlertCircle size={18} /><span>{aviso}</span></p>}
      {gps.error && <span className="error" role="alert">{gps.error}</span>}
      <Falta>{error}</Falta>
    </div>
  );
}
