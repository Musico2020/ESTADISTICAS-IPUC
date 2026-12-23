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

/** Las cifras de un teléfono, sin el 57 del país. */
const cifras = (t: string) => t.replace(/\D/g, "").replace(/^57(?=\d{10}$)/, "");

/** Con [telefono], un número se encuentra aunque esté escrito de otra forma (con espacios, guiones o +57). */
export function filtrarFilas<F>(filas: F[], consulta: string, texto: (f: F) => string, telefono?: (f: F) => string | null): F[] {
  const palabras = sinTildes(consulta).split(" ").filter(Boolean);
  if (!palabras.length) return filas;
  // Con letras, o con menos de 4 cifras, no se está buscando un teléfono.
  const numero = telefono && !/\p{L}/u.test(consulta) ? cifras(consulta) : "";
  const halladas = filas.filter((f) => {
    const t = sinTildes(texto(f));
    return palabras.every((p) => t.includes(p)) || (numero.length >= 4 && cifras(telefono?.(f) ?? "").includes(numero));
  });
  // Si quedan todas, la misma lista: así no se vuelve a pintar el mapa.
  return halladas.length === filas.length ? filas : halladas;
}
