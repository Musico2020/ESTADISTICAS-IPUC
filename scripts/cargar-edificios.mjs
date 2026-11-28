// Carga los contornos de casas del barrio en la tabla edificios.
// Fuentes: data/edificios-microsoft.json (Microsoft Global ML Building Footprints, detectadas por satélite, licencia ODbL)
// y data/edificios-osm.json (OpenStreetMap, ODbL). Se toman las de Microsoft y las de OSM que no se repiten con ellas,
// solo las que quedan dentro de las zonas (con 40 m de margen). Se puede ejecutar de nuevo: reemplaza lo cargado.
import fs from "node:fs";
import dotenv from "dotenv";
import * as turf from "@turf/turf";
import { createClient } from "@supabase/supabase-js";
dotenv.config({ path: ".env.local", quiet: true });

const db = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });
const zonas = JSON.parse(fs.readFileSync("supabase/seed/zonas.json", "utf8"));
const barrio = turf.buffer(turf.union(turf.featureCollection(zonas.map((z) => turf.feature(z.geometria)))), 0.04, { units: "kilometers" });

const cerrar = (anillo) => {
  const [a, b] = [anillo[0], anillo.at(-1)];
  return a[0] === b[0] && a[1] === b[1] ? anillo : [...anillo, a];
};
const dentro = (pol) => turf.booleanPointInPolygon(turf.centroid(pol), barrio);

const microsoft = JSON.parse(fs.readFileSync("data/edificios-microsoft.json", "utf8")).features
  .map((f) => turf.polygon([cerrar(f.geometry.coordinates[0])])).filter(dentro);
const osm = JSON.parse(fs.readFileSync("data/edificios-osm.json", "utf8")).elements
  .filter((w) => w.geometry?.length >= 3)
  .map((w) => turf.polygon([cerrar(w.geometry.map((p) => [p.lon, p.lat]))])).filter(dentro);

// Una casa de OSM se descarta si su centro cae dentro de una de Microsoft (es la misma casa).
const indice = turf.featureCollection(microsoft);
const osmNuevas = osm.filter((o) => {
  const c = turf.centroid(o);
  return !indice.features.some((m) => turf.booleanPointInPolygon(c, m));
});

const wkt = (pol) => `SRID=4326;POLYGON((${pol.geometry.coordinates[0].map(([x, y]) => `${x.toFixed(7)} ${y.toFixed(7)}`).join(",")}))`;
const filas = [
  ...microsoft.map((p) => ({ geom: wkt(p), fuente: "microsoft" })),
  ...osmNuevas.map((p) => ({ geom: wkt(p), fuente: "osm" })),
];

const borrado = await db.from("edificios").delete().gte("id", 0);
if (borrado.error) throw borrado.error;
for (let i = 0; i < filas.length; i += 500) {
  const { error } = await db.from("edificios").insert(filas.slice(i, i + 500));
  if (error) throw error;
}
console.log(`Casas cargadas: ${filas.length} (Microsoft ${microsoft.length}, OpenStreetMap ${osmNuevas.length})`);
