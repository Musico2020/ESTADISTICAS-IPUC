import { sinTildes } from "@/lib/texto";

export type CasaReciente = { direccion: string; dueno_casa: string; lat: number; lon: number };
type FilaCulto = { direccion: string; dueno_casa: string | null; lat: number; lon: number };

/** Casas distintas donde ya hubo culto. Las filas vienen de la más reciente a la más antigua. */
export function casasRecientes(filas: FilaCulto[], tope = 8): CasaReciente[] {
  const casas = new Map<string, CasaReciente>();
  for (const f of filas) {
    const clave = sinTildes(f.direccion);
    if (!clave || casas.has(clave)) continue;
    casas.set(clave, { direccion: f.direccion, dueno_casa: f.dueno_casa ?? "", lat: f.lat, lon: f.lon });
    if (casas.size === tope) break;
  }
  return [...casas.values()];
}
