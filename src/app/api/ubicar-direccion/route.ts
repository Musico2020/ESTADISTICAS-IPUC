import { NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
import vias from "../../../../data/vias-osm.json";
import manzanasSemilla from "../../../../supabase/seed/manzanas.json";
import { puntoDeDireccion, viasDeOverpass, type ManzanaGeo } from "@/lib/importar/direccion";
import { crearClienteServidor } from "@/lib/supabase/servidor";

// Ubica en el mapa una dirección escrita ("Calle 17A # 21-59", "Carrera 20 con 16") y devuelve un punto
// dentro de la manzana, frente a la casa. La usan los formularios de la web (sesión por cookie)
// y la app (token en Authorization). Las vías vienen de OpenStreetMap (data/vias-osm.json).
const VIAS = viasDeOverpass(vias as Parameters<typeof viasDeOverpass>[0]);
const MANZANAS: ManzanaGeo[] = (manzanasSemilla as { codigo: string; geometria: ManzanaGeo["geometria"] }[])
  .map((m) => ({ id: m.codigo, zona_id: m.codigo.slice(0, 3), geometria: m.geometria }));

async function hayUsuario(req: Request) {
  const token = req.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  if (token) {
    const db = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, { auth: { persistSession: false } });
    return !!(await db.auth.getUser(token)).data.user;
  }
  return !!(await (await crearClienteServidor()).auth.getUser()).data.user;
}

export async function GET(req: Request) {
  if (!(await hayUsuario(req))) return NextResponse.json({ error: "Inicie sesión" }, { status: 401 });
  const texto = new URL(req.url).searchParams.get("texto")?.slice(0, 200).trim() ?? "";
  if (!texto) return NextResponse.json({ error: "Escriba la dirección" }, { status: 400 });
  const r = puntoDeDireccion(texto, VIAS, MANZANAS);
  if (!r) {
    return NextResponse.json({ error: "No se encontró esa dirección en el mapa. Escríbala como «Calle 17A # 21-59» o marque la casa tocando el mapa." }, { status: 404 });
  }
  return NextResponse.json(r);
}
