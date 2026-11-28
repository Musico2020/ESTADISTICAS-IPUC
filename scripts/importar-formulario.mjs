// Importa las respuestas del formulario de Google (archivo .xlsx descargado de Sheets) como reportes de evangelismo.
//
//   node scripts/importar-formulario.mjs "imformes/archivo.xlsx"            muestra qué haría, sin guardar
//   node scripts/importar-formulario.mjs "imformes/archivo.xlsx" --guardar  guarda
//
// Cada dirección escrita se ubica en el mapa (src/lib/importar/direccion.ts) para marcar las manzanas trabajadas
// y la zona. El "Zona N" del formulario antiguo no coincide con los sectores actuales, así que las filas sin
// dirección útil van a la zona donde cayeron la mayoría de las jornadas con ese mismo "Zona N", y quedan
// pendientes de marcar manzanas. Ejecutarlo de nuevo no duplica: cada respuesta tiene una huella única.
import fs from "node:fs";
import ExcelJS from "exceljs";
import dotenv from "dotenv";
import { createClient } from "@supabase/supabase-js";
import { traducirFila } from "../src/lib/importar/leer.ts";
import { ubicarDirecciones, viasDeOverpass } from "../src/lib/importar/direccion.ts";
dotenv.config({ path: ".env.local", quiet: true });

const [archivo, opcion] = process.argv.slice(2);
if (!archivo) throw new Error("Indique el archivo .xlsx");
const guardar = opcion === "--guardar";
const db = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.SUPABASE_SERVICE_ROLE_KEY, { auth: { persistSession: false } });

const libro = new ExcelJS.Workbook();
await libro.xlsx.readFile(archivo);
const hoja = libro.worksheets[0];
const encabezados = hoja.getRow(1).values;
const filas = [];
hoja.eachRow((r, i) => {
  if (i === 1) return;
  const f = {};
  r.values.forEach((v, c) => { if (encabezados[c]) f[encabezados[c]] = v?.richText ? v.richText.map((t) => t.text).join("") : v; });
  filas.push(f);
});

const { data: zonas, error: e1 } = await db.from("zonas").select("id,numero,sectores(numero)");
const { data: manzanas, error: e2 } = await db.from("manzanas").select("id,zona_id,codigo,geometria").eq("activa", true);
const { data: admin, error: e3 } = await db.from("perfiles").select("id").eq("rol", "administrador").eq("activo", true).limit(1).single();
if (e1 || e2 || e3) throw e1 ?? e2 ?? e3;
const zonasLector = zonas.map((z) => ({ id: z.id, numero: z.numero, sector: z.sectores?.numero }));
const nombreZona = Object.fromEntries(zonas.map((z) => [z.id, `Zona ${z.numero}`]));
const vias = viasDeOverpass(JSON.parse(fs.readFileSync("data/vias-osm.json", "utf8")));

// Primera pasada: traducir y ubicar.
const traducidas = [];
for (const f of filas) {
  const r = await traducirFila(f, zonasLector);
  const etiqueta = String(Object.entries(f).find(([k]) => k.trim().toLowerCase().startsWith("zona"))?.[1] ?? "").trim();
  if (!r.ok) { traducidas.push({ etiqueta, error: r.motivo }); continue; }
  const u = r.reporte.direccion ? ubicarDirecciones(r.reporte.direccion, vias, manzanas) : { manzanas: [], leidas: [] };
  traducidas.push({ etiqueta, ...r, ubicacion: u });
}

// La zona más frecuente entre las jornadas ubicadas de cada "Zona N" del formulario.
const conteo = {};
for (const t of traducidas) {
  if (!t.ubicacion?.manzanas.length) continue;
  const zona = manzanas.find((m) => m.id === t.ubicacion.manzanas[0]).zona_id;
  conteo[t.etiqueta] ??= {};
  conteo[t.etiqueta][zona] = (conteo[t.etiqueta][zona] ?? 0) + 1;
}
const zonaFrecuente = Object.fromEntries(Object.entries(conteo).map(([k, v]) => [k, Object.entries(v).sort((a, b) => b[1] - a[1])[0][0]]));

// Segunda pasada: se vuelve a ubicar prefiriendo las manzanas del sector de esa zona frecuente,
// para que una dirección ambigua no salte a otro barrio.
const sectorDe = Object.fromEntries(zonas.map((z) => [z.id, z.sectores?.numero]));
for (const t of traducidas) {
  if (t.error || !t.reporte.direccion || !zonaFrecuente[t.etiqueta]) continue;
  const sector = sectorDe[zonaFrecuente[t.etiqueta]];
  const preferidas = new Set(zonas.filter((z) => z.sectores?.numero === sector).map((z) => z.id));
  t.ubicacion = ubicarDirecciones(t.reporte.direccion, vias, manzanas, preferidas);
}

const lote = [];
let ubicadas = 0, porZonaFrecuente = 0, errores = 0;
for (const t of traducidas) {
  if (t.error) { errores++; console.log("NO SE IMPORTA:", t.error); continue; }
  const r = { ...t.reporte };
  const ids = t.ubicacion.manzanas;
  if (ids.length) {
    ubicadas++;
    r.zona_id = manzanas.find((m) => m.id === ids[0]).zona_id;
  } else if (zonaFrecuente[t.etiqueta]) {
    porZonaFrecuente++;
    r.zona_id = zonaFrecuente[t.etiqueta];
  }
  lote.push({ reporte: r, casos: t.casos, manzanas: ids });
  const codigos = ids.map((id) => manzanas.find((m) => m.id === id).codigo).join(", ");
  console.log(`${r.fecha_jornada}  ${t.etiqueta.padEnd(7)} -> ${nombreZona[r.zona_id].padEnd(8)} ${codigos ? `manzanas ${codigos}` : "(sin manzanas: revisar)"}  | ${String(r.direccion ?? "").slice(0, 50)}`);
}
console.log(`\n${lote.length} jornadas: ${ubicadas} ubicadas por la dirección, ${porZonaFrecuente} por la zona más frecuente; ${errores} con error.`);

if (!guardar) {
  console.log("Prueba: no se guardó nada. Agregue --guardar para importar.");
  process.exit(0);
}

let nuevas = 0;
for (const { reporte, casos, manzanas: ids } of lote) {
  const { data, error } = await db.from("reportes")
    .upsert({ ...reporte, creado_por: admin.id, origen: "google_forms", manzanas_pendientes: ids.length === 0 }, { onConflict: "huella_importacion", ignoreDuplicates: true })
    .select("id");
  if (error) throw error;
  if (!data.length) continue;
  nuevas++;
  const id = data[0].id;
  if (ids.length) {
    const m = await db.from("reporte_manzanas").insert(ids.map((manzana_id) => ({ reporte_id: id, manzana_id })));
    if (m.error) throw m.error;
  }
  if (casos.length) {
    const c = await db.from("casos_especiales").insert(casos.map((x) => ({ reporte_id: id, zona_id: reporte.zona_id, tipo: x.tipo, descripcion: x.descripcion || "Sin descripción" })));
    if (c.error) throw c.error;
  }
}
console.log(`Guardadas ${nuevas} jornadas nuevas (las ya importadas se omiten).`);
