import { sinTildes } from "@/lib/texto";

export type Valor = string | number | null;
/** Lo más que se carga en una lista; al llegar, la página avisa. */
export const TOPE = 1000;

/** Copia ordenada. Los empates conservan el orden en que llegaron y lo vacío va al final en los dos sentidos. */
export function ordenarFilas<F>(filas: F[], valor: (f: F) => Valor, descendente: boolean): F[] {
  return [...filas].sort((a, b) => {
    const x = valor(a), y = valor(b);
    if (x === null || y === null) return x === y ? 0 : x === null ? 1 : -1;
    const r = typeof x === "number" && typeof y === "number" ? x - y : String(x).localeCompare(String(y), "es", { numeric: true });
    return descendente ? -r : r;
  });
}

export function filtrarFilas<F>(filas: F[], consulta: string, texto: (f: F) => string): F[] {
  const palabras = sinTildes(consulta).split(" ").filter(Boolean);
  if (!palabras.length) return filas;
  const halladas = filas.filter((f) => { const t = sinTildes(texto(f)); return palabras.every((p) => t.includes(p)); });
  // Si quedan todas, la misma lista: así no se vuelve a pintar el mapa.
  return halladas.length === filas.length ? filas : halladas;
}
