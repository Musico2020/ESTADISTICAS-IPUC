"use client";
import { useEffect, useState } from "react";
import { casasRecientes, type CasaReciente } from "@/lib/culto/recientes";
import { crearClienteNavegador } from "@/lib/supabase/cliente";

/** Casas donde ya hubo culto en la zona: tocar una llena dirección, dueño y punto. [vuelta] la recarga. */
export default function CasasRecientes({ zonaId, vuelta, elegida, alElegir }: {
  zonaId: string; vuelta: number; elegida: string; alElegir: (c: CasaReciente) => void;
}) {
  const [r, setR] = useState<{ zona: string; casas: CasaReciente[] }>({ zona: "", casas: [] });
  useEffect(() => {
    if (!zonaId) return;
    let vigente = true;
    void crearClienteNavegador().from("cultos").select("direccion,dueno_casa,lat,lon").eq("zona_id", zonaId)
      .order("fecha", { ascending: false }).limit(200)
      .then(({ data }) => { if (vigente) setR({ zona: zonaId, casas: casasRecientes(data ?? []) }); });
    return () => { vigente = false; };
  }, [zonaId, vuelta]);
  // Sin conexión o sin cultos anteriores no se muestra nada: la dirección se escribe igual.
  if (r.zona !== zonaId || r.casas.length === 0) return null;
  return (
    <div className="recientes" role="group" aria-label="Casas recientes">
      <p>Casas recientes</p>
      <div>
        {r.casas.map((c) => (
          <button key={c.direccion} type="button" aria-pressed={elegida === c.direccion} onClick={() => alElegir(c)}>
            <b>{c.direccion}</b>{c.dueno_casa && <small>{c.dueno_casa}</small>}
          </button>
        ))}
      </div>
    </div>
  );
}
