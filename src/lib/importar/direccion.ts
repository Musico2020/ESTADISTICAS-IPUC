// Ubica en el mapa las direcciones escritas a mano en el formulario de Google y devuelve las manzanas trabajadas.
//
// En Valledupar una placa como "Calle 17A # 21-59" es una casa sobre la Calle 17A, a unos 59 m de la Carrera 21
// yendo hacia la Carrera 22. "Carrera 20 con 16" es el cruce de las dos vías. Las calles y diagonales se cruzan
// con carreras y transversales, y al revés. Con las vías de OpenStreetMap se busca el cruce, se avanza los metros
// de la placa y se toma la manzana más cercana a ese punto.
import * as turf from "@turf/turf";
import type { Feature, LineString, MultiPolygon, Point, Polygon } from "geojson";

export type Via = { nombre: string; linea: Feature<LineString> };
export type ManzanaGeo = { id: string; zona_id: string; geometria: Polygon | MultiPolygon };
export type Ubicacion = { manzanas: string[]; puntos: Feature<Point>[]; leidas: string[] };

type Tipo = "calle" | "carrera" | "diagonal" | "transversal";
const CRUZA: Record<Tipo, Tipo[]> = {
  calle: ["carrera", "transversal"], diagonal: ["carrera", "transversal"],
  carrera: ["calle", "diagonal"], transversal: ["calle", "diagonal"],
};

const SIN_TILDES = (t: string) => t.normalize("NFKD").replace(/[̀-ͯ]/g, "");

/** Texto en minúsculas, sin tildes ni letras decorativas, con los tipos de vía escritos completos. */
export function normalizarDireccion(texto: string): string {
  return SIN_TILDES(texto.normalize("NFKC")).toLowerCase()
    .replace(/[,;]|\by\b/g, " ; ")
    .replace(/\b(karrera|carrera|kra|cra|cr|kr)\.?(?=\s*\d|\b)/g, " carrera ")
    .replace(/\b(diagonal|diag|dig|dg)\.?(?=\s*\d|\b)/g, " diagonal ")
    .replace(/\b(transversal|tranversal|trasversal|transv|tranv|trans|tv)\.?(?=\s*\d|\b)/g, " transversal ")
    .replace(/\b(calle|celle|cll|cl)\.?(?=\s*\d|\b)/g, " calle ")
    .replace(/(\d)\s*([a-g])\b/g, "$1$2")
    .replace(/[#$:_]/g, " # ")
    .replace(/\s+/g, " ")
    .trim();
}

/** "Calle 17A" → "calle 17a"; "Calle 18 Bis" → "calle 18bis". */
export const claveVia = (nombre: string) => SIN_TILDES(nombre).toLowerCase().replace(/\s+bis\b/g, "bis").replace(/\s+/g, " ").trim();

type Pieza = { tipo: Tipo; numero: string; cruce: string; metros: number | null };

const NUM = "(\\d{1,2}[a-g]?(?:bis)?)";
const TIPO = "(calle|carrera|diagonal|transversal)";

/** Lee las direcciones de un texto. Una placa sin vía ("#21-41") repite la vía de la anterior. */
export function leerDirecciones(texto: string): Pieza[] {
  const piezas: Pieza[] = [];
  let anterior: Tipo | null = null;
  let numeroAnterior = "";
  for (const parte of normalizarDireccion(texto).split(" ; ")) {
    const placa = parte.match(new RegExp(`${TIPO}?\\s*${NUM}?\\s*#\\s*${NUM}\\s*-?\\s*(\\d{1,3})?`));
    const cruce = parte.match(new RegExp(`${TIPO}\\s*${NUM}\\s*(?:con|${TIPO})\\s*(?:${TIPO}\\s*)?${NUM}`));
    // "Calle18a19c": dos números con letra, pegados.
    const pegado = parte.match(new RegExp(`${TIPO}\\s*(\\d{1,2}[a-g])(\\d{1,2}[a-g])\\b`));
    if (placa && (placa[2] || numeroAnterior)) {
      // Sin tipo de vía ("17A#21-28") se toma el de la dirección anterior o, si no hay, calle.
      const tipo: Tipo = (placa[1] as Tipo | undefined) ?? anterior ?? "calle";
      const numero = placa[2] ?? numeroAnterior;
      piezas.push({ tipo, numero, cruce: placa[3], metros: placa[4] ? Math.min(+placa[4], 120) : null });
      anterior = tipo;
      numeroAnterior = numero;
    } else if (cruce) {
      piezas.push({ tipo: cruce[1] as Tipo, numero: cruce[2], cruce: cruce[5], metros: null });
      anterior = cruce[1] as Tipo;
      numeroAnterior = cruce[2];
    } else if (pegado) {
      piezas.push({ tipo: pegado[1] as Tipo, numero: pegado[2], cruce: pegado[3], metros: null });
    }
  }
  return piezas;
}

function siguiente(numero: string): string {
  const n = parseInt(numero, 10);
  return String(n + 1);
}

// Todos los cruces entre dos vías. Hay vías con el mismo nombre en varios barrios, por eso pueden ser varios.
// Si dos tramos no se tocan pero quedan a menos de 40 m (la vía termina antes en el mapa), cuenta como cruce.
function crucesDe(a: Via[], b: Via[]): Feature<Point>[] {
  const cruces: Feature<Point>[] = [];
  for (const x of a) for (const y of b) {
    const exactos = turf.lineIntersect(x.linea, y.linea).features;
    if (exactos.length) { cruces.push(...exactos); continue; }
    let mejor: { p: Feature<Point>; d: number } | null = null;
    for (const v of [y.linea.geometry.coordinates[0], y.linea.geometry.coordinates.at(-1)!]) {
      const p = turf.nearestPointOnLine(x.linea, v, { units: "meters" });
      const d = p.properties.dist ?? Infinity;
      if (d < 40 && (!mejor || d < mejor.d)) mejor = { p: turf.point(p.geometry.coordinates), d };
    }
    if (mejor) cruces.push(mejor.p);
  }
  return cruces;
}

const masCercano = (desde: Feature<Point>, puntos: Feature<Point>[]) =>
  puntos.map((p) => ({ p, d: turf.distance(desde, p, { units: "meters" }) })).sort((a, b) => a.d - b.d)[0];

/** Ubica cada dirección del texto y devuelve las manzanas más cercanas (preferiblemente de las zonas dadas). */
export function ubicarDirecciones(texto: string, vias: Via[], manzanas: ManzanaGeo[], zonasPreferidas: Set<string> = new Set()): Ubicacion {
  const porClave = new Map<string, Via[]>();
  for (const v of vias) {
    const k = claveVia(v.nombre);
    porClave.set(k, [...(porClave.get(k) ?? []), v]);
  }
  const resultado: Ubicacion = { manzanas: [], puntos: [], leidas: [] };
  for (const pieza of leerDirecciones(texto)) {
    const principal = porClave.get(`${pieza.tipo} ${pieza.numero}`);
    if (!principal) continue;
    // Cada cruce posible da un punto candidato; se queda el que cae junto a una manzana del barrio.
    const candidatos: Feature<Point>[] = [];
    for (const tipoCruce of CRUZA[pieza.tipo]) {
      const cruzada = porClave.get(`${tipoCruce} ${pieza.cruce}`);
      if (!cruzada) continue;
      const proximas = crucesDe(principal, porClave.get(`${tipoCruce} ${siguiente(pieza.cruce)}`) ?? []);
      for (const p of crucesDe(principal, cruzada)) {
        // Se avanza por la vía principal hacia la siguiente vía cruzada, los metros de la placa.
        const destino = pieza.metros ? masCercano(p, proximas) : undefined;
        if (destino && pieza.metros && destino.d < 200) {
          const avance = Math.min(pieza.metros, destino.d * 0.85);
          candidatos.push(turf.along(turf.lineString([p.geometry.coordinates, destino.p.geometry.coordinates]), avance, { units: "meters" }));
        } else {
          candidatos.push(p);
        }
      }
    }
    let mejor: { punto: Feature<Point>; m: ManzanaGeo; d: number } | null = null;
    for (const punto of candidatos) {
      for (const m of manzanas) {
        const d = turf.pointToPolygonDistance(punto, m.geometria, { units: "meters" });
        if (d >= 35) continue;
        // Las zonas preferidas ganan; dentro de ellas, la manzana más cercana.
        const castigo = zonasPreferidas.size && !zonasPreferidas.has(m.zona_id) ? 1000 : 0;
        if (!mejor || d + castigo < mejor.d) mejor = { punto, m, d: d + castigo };
      }
    }
    if (!mejor) continue;
    const { punto, m: elegida } = mejor;
    resultado.puntos.push(punto);
    resultado.leidas.push(`${pieza.tipo} ${pieza.numero} # ${pieza.cruce}${pieza.metros !== null ? `-${pieza.metros}` : ""}`);
    if (!resultado.manzanas.includes(elegida.id)) resultado.manzanas.push(elegida.id);
  }
  return resultado;
}

/**
 * El punto de una sola dirección escrita en un formulario, ya metido en la manzana (unos 6 m adentro
 * desde el borde más cercano a la calle) para que la base de datos encuentre la casa en ese lote.
 */
export function puntoDeDireccion(texto: string, vias: Via[], manzanas: ManzanaGeo[]): { lat: number; lon: number; leida: string } | null {
  const u = ubicarDirecciones(texto, vias, manzanas);
  if (!u.puntos.length) return null;
  const punto = u.puntos[0];
  const manzana = manzanas.find((m) => m.id === u.manzanas[0]);
  if (!manzana) return null;
  const borde = turf.polygonToLine(turf.feature(manzana.geometria));
  const lineas = borde.type === "FeatureCollection" ? borde.features : [borde];
  const enBorde = lineas
    .map((l) => turf.nearestPointOnLine(l as Feature<LineString>, punto, { units: "meters" }))
    .sort((a, b) => (a.properties.dist ?? 0) - (b.properties.dist ?? 0))[0];
  const centro = turf.centroid(turf.feature(manzana.geometria));
  const adentro = turf.destination(enBorde, 0.006, turf.bearing(enBorde, centro));
  const [lon, lat] = adentro.geometry.coordinates;
  return { lat, lon, leida: u.leidas[0] };
}

/** Convierte las vías del archivo de Overpass en líneas con nombre. */
export function viasDeOverpass(datos: { elements: { type: string; tags?: { name?: string }; geometry?: { lat: number; lon: number }[] }[] }): Via[] {
  return datos.elements
    .filter((e) => e.type === "way" && e.tags?.name && (e.geometry?.length ?? 0) >= 2)
    .map((e) => ({ nombre: e.tags!.name!, linea: turf.lineString(e.geometry!.map((p) => [p.lon, p.lat])) }));
}
