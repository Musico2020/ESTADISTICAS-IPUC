import { randomUUID } from "node:crypto";
import dotenv from "dotenv";
import { createClient, SupabaseClient } from "@supabase/supabase-js";
import { afterAll, beforeAll, describe, expect, it } from "vitest";
dotenv.config({ path: ".env.local" });

const URL = process.env.NEXT_PUBLIC_SUPABASE_URL!;
const ANON = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!;
const srv = createClient(URL, process.env.SUPABASE_SERVICE_ROLE_KEY!);
const creados: string[] = [];

async function usuario(rol: string, zona_id: string | null, sector_id: string | null = null) {
  const email = `prueba-${randomUUID()}@example.com`, password = randomUUID();
  const { data, error } = await srv.auth.admin.createUser({ email, password, email_confirm: true });
  if (error) throw error;
  creados.push(data.user.id);
  const r = await srv.from("perfiles").insert({ id: data.user.id, nombre_completo: "Prueba", rol, zona_id, sector_id });
  if (r.error) throw r.error;
  const c = createClient(URL, ANON, { auth: { persistSession: false } });
  const s = await c.auth.signInWithPassword({ email, password });
  if (s.error) throw s.error;
  return { c, id: data.user.id };
}

const base = (zona_id: string) => ({
  zona_id, responsable_nombre: "R", coordinador_nombre: "C", fecha_jornada: "2099-01-15",
  hogares_visitados: 3, personas_contactadas: 5, personas_aceptan_visita: 1, nombres_visita: "NOMBRE-SECRETO",
  resultado_espiritual: "TEXTO-SECRETO", evangelismo_ninos: false, receptividad: 4, dificultad: "ninguna",
});

let z1: string, z2: string, zVecina: string, s1: string, s2: string, m1: string, m2: string, mVecina: string;
let c1: SupabaseClient, c2: SupabaseClient, admin: SupabaseClient, reporteZ1: string;

beforeAll(async () => {
  const { data: zonas } = await srv.from("zonas").select("id,numero,sector_id").order("numero");
  // z1 y zVecina están en el sector 1; z2 en el sector 2.
  const zn = (n: number) => zonas!.find((z) => z.numero === n)!;
  z1 = zn(1).id; zVecina = zn(2).id; z2 = zn(4).id; s1 = zn(1).sector_id; s2 = zn(4).sector_id;
  const pick = async (z: string) => (await srv.from("manzanas").select("id").eq("zona_id", z).limit(1).single()).data!.id;
  m1 = await pick(z1); m2 = await pick(z2); mVecina = await pick(zVecina);
  c1 = (await usuario("lider_zona", z1)).c;
  c2 = (await usuario("lider_zona", z2)).c;
  admin = (await usuario("administrador", null)).c;
  const r = await c1.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m1],
    p_casos: [{ tipo: "enfermo", descripcion: "CASO-SECRETO" }] });
  if (r.error) throw r.error;
  reporteZ1 = r.data;
});

afterAll(async () => {
  await srv.from("reportes").delete().gte("fecha_jornada", "2099-01-01");
  await Promise.all(creados.map((id) => srv.auth.admin.deleteUser(id)));
});

describe("aislamiento por zona", () => {
  it("el coordinador de otra zona no ve el reporte", async () => {
    expect((await c2.from("reportes").select("id").eq("id", reporteZ1)).data).toEqual([]);
  });
  it("el coordinador de otra zona no ve el caso especial", async () => {
    expect((await c2.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toEqual([]);
  });
  it("el coordinador de la zona y el administrador sí lo ven", async () => {
    expect((await c1.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
    expect((await admin.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toHaveLength(1);
  });
  it("un coordinador no puede crear reportes en otra zona", async () => {
    const r = await c2.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("no se pueden marcar manzanas de otra zona", async () => {
    const r = await c1.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m2], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("un coordinador no puede editar reportes de otra zona", async () => {
    const r = await c2.rpc("guardar_reporte", { p_id: reporteZ1, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("un coordinador no puede eliminar reportes", async () => {
    await c1.from("reportes").delete().eq("id", reporteZ1);
    expect((await srv.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
  });
});

describe("escalada de privilegios", () => {
  it("un coordinador no puede volverse administrador", async () => {
    const yo = (await c1.auth.getUser()).data.user!.id;
    await c1.from("perfiles").update({ rol: "administrador" }).eq("id", yo);
    expect((await srv.from("perfiles").select("rol").eq("id", yo).single()).data!.rol).toBe("lider_zona");
  });
  it("un coordinador no puede importar", async () => {
    expect((await c1.rpc("importar_reportes", { p_filas: [] })).error).not.toBeNull();
  });
});

describe("funciones agregadas", () => {
  it("estadisticas no expone texto libre a otra zona", async () => {
    const r = await c2.rpc("estadisticas", { p_desde: "2099-01-01", p_hasta: "2099-12-31" });
    expect(r.error).toBeNull();
    expect(r.data.totales.jornadas).toBeGreaterThanOrEqual(1);
    expect(JSON.stringify(r.data)).not.toMatch(/SECRETO/);
  });
  it("estado_manzanas muestra la manzana sin datos personales", async () => {
    const r = await c2.rpc("estado_manzanas", { p_desde: "2099-01-01", p_hasta: "2099-12-31" });
    expect(r.data!.map((x: { manzana_id: string }) => x.manzana_id)).toContain(m1);
    expect(JSON.stringify(r.data)).not.toMatch(/SECRETO/);
  });
  it("un visitante sin sesión no puede leer nada", async () => {
    const a = createClient(URL, ANON, { auth: { persistSession: false } });
    expect((await a.rpc("estadisticas", { p_desde: "2099-01-01", p_hasta: "2099-12-31" })).error).not.toBeNull();
    expect((await a.from("reportes").select("id")).data ?? []).toEqual([]);
    expect((await a.from("manzanas").select("id")).data ?? []).toEqual([]);
  });
  it("un usuario desactivado pierde el acceso", async () => {
    const { c, id } = await usuario("lider_zona", z1);
    await srv.from("perfiles").update({ activo: false }).eq("id", id);
    expect((await c.from("reportes").select("id").eq("id", reporteZ1)).data).toEqual([]);
    expect((await c.rpc("estado_manzanas", { p_desde: "2099-01-01", p_hasta: "2099-12-31" })).error).not.toBeNull();
  });
});

describe("rol usuario (todas las zonas)", () => {
  let u: SupabaseClient, reporteU: string;
  beforeAll(async () => {
    u = (await usuario("usuario", null)).c;
    const r = await u.rpc("guardar_reporte", { p_id: null, p_reporte: base(z2), p_manzanas: [m2], p_casos: [] });
    if (r.error) throw r.error;
    reporteU = r.data;
  });
  it("ve reportes y casos de cualquier zona", async () => {
    expect((await u.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
    expect((await u.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toHaveLength(1);
  });
  it("reporta en cualquier zona y edita lo suyo", async () => {
    const r = await u.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).toBeNull();
    const e = await u.rpc("guardar_reporte", { p_id: reporteU, p_reporte: base(z2), p_manzanas: [m2], p_casos: [] });
    expect(e.error).toBeNull();
  });
  it("no edita reportes de otra persona", async () => {
    const r = await u.rpc("guardar_reporte", { p_id: reporteZ1, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("no marca una manzana que no sea de la zona del reporte", async () => {
    const r = await u.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m2], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("no elimina reportes", async () => {
    await u.from("reportes").delete().eq("id", reporteZ1);
    expect((await srv.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
  });
  it("no se vuelve administrador ni ve otros perfiles", async () => {
    const yo = (await u.auth.getUser()).data.user!.id;
    await u.from("perfiles").update({ rol: "administrador" }).eq("id", yo);
    expect((await srv.from("perfiles").select("rol").eq("id", yo).single()).data!.rol).toBe("usuario");
    const p = (await u.from("perfiles").select("id")).data!;
    expect(p.map((x: { id: string }) => x.id)).toEqual([yo]);
  });
  it("no importa ni cambia manzanas", async () => {
    expect((await u.rpc("importar_reportes", { p_filas: [] })).error).not.toBeNull();
    await u.from("manzanas").update({ activa: false }).eq("id", m1);
    expect((await srv.from("manzanas").select("activa").eq("id", m1).single()).data!.activa).toBe(true);
  });
});

describe("jerarquía de sectores y zonas", () => {
  it("un líder no ve la zona vecina aunque sea de su mismo sector", async () => {
    const { c } = await usuario("lider_zona", zVecina);
    expect((await c.from("reportes").select("id").eq("id", reporteZ1)).data).toEqual([]);
    const r = await c.rpc("guardar_reporte", { p_id: null, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("un líder no corrige el reporte de otro líder de su zona", async () => {
    const { c } = await usuario("lider_zona", z1);
    const r = await c.rpc("guardar_reporte", { p_id: reporteZ1, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("el coordinador de zona ve y corrige los reportes de su zona", async () => {
    const { c } = await usuario("coordinador_zona", z1);
    expect((await c.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toHaveLength(1);
    const r = await c.rpc("guardar_reporte", { p_id: reporteZ1, p_reporte: base(z1), p_manzanas: [m1], p_casos: [{ tipo: "enfermo", descripcion: "CASO-SECRETO" }] });
    expect(r.error).toBeNull();
  });
  it("el coordinador de zona no ve otra zona", async () => {
    const { c } = await usuario("coordinador_zona", zVecina);
    expect((await c.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toEqual([]);
  });
  it("el coordinador de sector ve y corrige en las zonas de su sector", async () => {
    const { c } = await usuario("coordinador_sector", null, s1);
    expect((await c.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
    const r = await c.rpc("guardar_reporte", { p_id: null, p_reporte: base(zVecina), p_manzanas: [mVecina], p_casos: [] });
    expect(r.error).toBeNull();
  });
  it("el coordinador de sector no ve otro sector", async () => {
    const { c } = await usuario("coordinador_sector", null, s2);
    expect((await c.from("reportes").select("id").eq("id", reporteZ1)).data).toEqual([]);
    expect((await c.from("casos_especiales").select("id").eq("reporte_id", reporteZ1)).data).toEqual([]);
    const r = await c.rpc("guardar_reporte", { p_id: reporteZ1, p_reporte: base(z1), p_manzanas: [m1], p_casos: [] });
    expect(r.error).not.toBeNull();
  });
  it("ningún coordinador elimina reportes", async () => {
    const { c } = await usuario("coordinador_sector", null, s1);
    await c.from("reportes").delete().eq("id", reporteZ1);
    expect((await srv.from("reportes").select("id").eq("id", reporteZ1)).data).toHaveLength(1);
  });
  it("un perfil sin su sector o zona se rechaza", async () => {
    const { data } = await srv.auth.admin.createUser({ email: `prueba-${randomUUID()}@example.com`, password: randomUUID(), email_confirm: true });
    creados.push(data.user!.id);
    expect((await srv.from("perfiles").insert({ id: data.user!.id, nombre_completo: "X", rol: "coordinador_sector" })).error).not.toBeNull();
    expect((await srv.from("perfiles").insert({ id: data.user!.id, nombre_completo: "X", rol: "lider_zona" })).error).not.toBeNull();
  });
});

describe("cultos en casas", () => {
  const culto = (zona_id: string) => ({ zona_id, fecha: "2099-01-20", direccion: "DIRECCION-SECRETA", lat: 10.46, lon: -73.25,
    hermanos: 5, amigos: 2, ninos: 1, ofrenda: 20000, hubo_enfermos: true, se_oro_enfermos: true });
  let lider: SupabaseClient, cultoZ1: string;
  beforeAll(async () => {
    lider = (await usuario("lider_zona", z1)).c;
    const r = await lider.from("cultos").insert(culto(z1)).select("id").single();
    if (r.error) throw r.error;
    cultoZ1 = r.data.id;
  });
  afterAll(async () => { await srv.from("cultos").delete().eq("fecha", "2099-01-20"); });
  it("un líder registra en su zona y no en otra", async () => {
    expect((await lider.from("cultos").insert(culto(zVecina))).error).not.toBeNull();
  });
  it("otra zona no ve el culto ni su ofrenda", async () => {
    const { c } = await usuario("lider_zona", zVecina);
    expect((await c.from("cultos").select("id").eq("id", cultoZ1)).data).toEqual([]);
  });
  it("el coordinador de sector lo ve y lo corrige; el de otro sector no", async () => {
    const a = (await usuario("coordinador_sector", null, s1)).c;
    expect((await a.from("cultos").update({ hermanos: 6 }).eq("id", cultoZ1).select("hermanos")).data).toEqual([{ hermanos: 6 }]);
    const b = (await usuario("coordinador_sector", null, s2)).c;
    expect((await b.from("cultos").select("id").eq("id", cultoZ1)).data).toEqual([]);
    expect((await b.from("cultos").update({ hermanos: 99 }).eq("id", cultoZ1).select("id")).data).toEqual([]);
  });
  it("otro líder de la misma zona no lo corrige", async () => {
    const { c } = await usuario("lider_zona", z1);
    expect((await c.from("cultos").update({ hermanos: 99 }).eq("id", cultoZ1).select("id")).data).toEqual([]);
  });
  it("al corregir no se puede cambiar el autor", async () => {
    const yo = (await lider.auth.getUser()).data.user!.id;
    await lider.from("cultos").update({ creado_por: "00000000-0000-0000-0000-000000000000", hermanos: 7 }).eq("id", cultoZ1);
    expect((await srv.from("cultos").select("creado_por").eq("id", cultoZ1).single()).data!.creado_por).toBe(yo);
  });
  it("nadie salvo el administrador elimina", async () => {
    await lider.from("cultos").delete().eq("id", cultoZ1);
    expect((await srv.from("cultos").select("id").eq("id", cultoZ1)).data).toHaveLength(1);
  });
  it("un visitante sin sesión no lee cultos", async () => {
    const a = createClient(URL, ANON, { auth: { persistSession: false } });
    expect((await a.from("cultos").select("id")).data ?? []).toEqual([]);
  });
});

describe("VIS: hogares con su familia, amigos y visitas", () => {
  const hogar = (zona_id: string, c: Record<string, unknown> = {}) => ({
    zona_id, familia: "FAMILIA-SECRETA", direccion: "Calle 1", telefono: "3001234567", calamidad: "CALAMIDAD-SECRETA", autorizacion_menores: true, ...c,
  });
  const adulto = { nombre: "MADRE-SECRETA", edad: 34, parentesco: "Madre" };
  const nino = { nombre: "NINO-SECRETO", edad: 8, parentesco: "Hijo" };
  let lider: SupabaseClient, hogarZ1: string;
  beforeAll(async () => {
    lider = (await usuario("lider_zona", z1)).c;
    const r = await lider.rpc("guardar_hogar", { p_hogar: hogar(z1), p_integrantes: [adulto, nino] });
    if (r.error) throw r.error;
    hogarZ1 = r.data;
  });
  afterAll(async () => {
    await srv.from("hogares").delete().like("familia", "FAMILIA-%");
    await srv.from("personas").delete().eq("nombre", "AMIGO-SECRETO");
  });

  it("guarda el hogar con sus integrantes en la zona del hogar", async () => {
    const { data } = await srv.from("personas").select("tipo,zona_id,nombre,hogar_id").eq("hogar_id", hogarZ1).order("nombre");
    expect(data).toEqual([
      { tipo: "integrante", zona_id: z1, nombre: "MADRE-SECRETA", hogar_id: hogarZ1 },
      { tipo: "integrante", zona_id: z1, nombre: "NINO-SECRETO", hogar_id: hogarZ1 },
    ]);
  });
  it("sin autorización la base de datos rechaza menores, y no deja el hogar a medias", async () => {
    const r = await lider.rpc("guardar_hogar", { p_hogar: hogar(z1, { familia: "FAMILIA-SIN-PERMISO", autorizacion_menores: false }), p_integrantes: [adulto, nino] });
    expect(r.error).not.toBeNull();
    expect((await srv.from("hogares").select("id").eq("familia", "FAMILIA-SIN-PERMISO")).data).toEqual([]);
    // Tampoco se cuela un menor insertándolo directo ni quitando la autorización después.
    const directo = await lider.from("personas").insert({ tipo: "integrante", hogar_id: hogarZ1, zona_id: z1, nombre: "X", edad: 5 });
    expect(directo.error).toBeNull();
    await srv.from("hogares").update({ autorizacion_menores: false }).eq("id", hogarZ1).then((x) => expect(x.error).not.toBeNull());
    await srv.from("personas").delete().eq("hogar_id", hogarZ1).eq("nombre", "X");
    const h2 = await srv.from("hogares").insert({ ...hogar(z1, { familia: "FAMILIA-SIN-PERMISO-2", autorizacion_menores: false }), creado_por: (await lider.auth.getUser()).data.user!.id }).select("id").single();
    const menor = await lider.from("personas").insert({ tipo: "integrante", hogar_id: h2.data!.id, zona_id: z1, nombre: "Y", edad: 5 });
    expect(menor.error).not.toBeNull();
  });
  it("un integrante no puede quedar en otra zona que su hogar", async () => {
    const r = await lider.from("personas").insert({ tipo: "integrante", hogar_id: hogarZ1, zona_id: zVecina, nombre: "MOVIDO", edad: 40 }).select("zona_id").single();
    expect(r.data?.zona_id).toBe(z1);
    await srv.from("personas").delete().eq("nombre", "MOVIDO");
  });
  it("otra zona no ve el hogar, sus integrantes ni sus visitas", async () => {
    await lider.from("visitas").insert({ hogar_id: hogarZ1, zona_id: z1, fecha: "2099-03-01", notas: "VISITA-SECRETA" });
    const { c } = await usuario("lider_zona", zVecina);
    expect((await c.from("hogares").select("id").eq("id", hogarZ1)).data).toEqual([]);
    expect((await c.from("personas").select("id").eq("hogar_id", hogarZ1)).data).toEqual([]);
    expect((await c.from("visitas").select("id").eq("hogar_id", hogarZ1)).data).toEqual([]);
  });
  it("no se puede colar una visita en otra zona cambiando su zona", async () => {
    const { c } = await usuario("lider_zona", zVecina);
    expect((await c.from("visitas").insert({ hogar_id: hogarZ1, zona_id: zVecina, fecha: "2099-03-02" })).error).not.toBeNull();
  });
  it("el coordinador de sector ve el hogar; el de otro sector no", async () => {
    const a = (await usuario("coordinador_sector", null, s1)).c;
    expect((await a.from("hogares").select("calamidad").eq("id", hogarZ1)).data).toEqual([{ calamidad: "CALAMIDAD-SECRETA" }]);
    const b = (await usuario("coordinador_sector", null, s2)).c;
    expect((await b.from("hogares").select("id").eq("id", hogarZ1)).data).toEqual([]);
  });
  it("otro líder de la zona registra visitas pero no corrige ni vacía el hogar ajeno", async () => {
    const { c } = await usuario("lider_zona", z1);
    expect((await c.from("visitas").insert({ hogar_id: hogarZ1, zona_id: z1, fecha: "2099-03-03" })).error).toBeNull();
    expect((await c.rpc("guardar_hogar", { p_hogar: hogar(z1, { id: hogarZ1, familia: "FAMILIA-CAMBIADA" }), p_integrantes: [] })).error).not.toBeNull();
    await c.from("personas").delete().eq("hogar_id", hogarZ1);
    expect((await srv.from("personas").select("id").eq("hogar_id", hogarZ1)).data).toHaveLength(2);
  });
  it("quien registró el hogar lo corrige y quita integrantes", async () => {
    const { data: miembros } = await lider.from("personas").select("id,nombre").eq("hogar_id", hogarZ1);
    const madre = miembros!.find((m) => m.nombre === "MADRE-SECRETA")!;
    const r = await lider.rpc("guardar_hogar", { p_hogar: hogar(z1, { id: hogarZ1, familia: "FAMILIA-SECRETA" }), p_integrantes: [{ ...adulto, id: madre.id, edad: 35 }] });
    expect(r.error).toBeNull();
    expect((await srv.from("personas").select("nombre,edad").eq("hogar_id", hogarZ1)).data).toEqual([{ nombre: "MADRE-SECRETA", edad: 35 }]);
  });
  it("solo el administrador elimina hogares", async () => {
    await lider.from("hogares").delete().eq("id", hogarZ1);
    expect((await srv.from("hogares").select("id").eq("id", hogarZ1)).data).toHaveLength(1);
  });
  it("las fichas de amigo siguen funcionando y nino_vis ya no existe", async () => {
    expect((await lider.from("personas").insert({ tipo: "amigo", zona_id: z1, nombre: "AMIGO-SECRETO" })).error).toBeNull();
    expect((await lider.from("personas").insert({ tipo: "nino_vis", zona_id: z1, nombre: "AMIGO-SECRETO" })).error).not.toBeNull();
  });
  it("las funciones agregadas cuentan hogares sin exponer nombres", async () => {
    const r = await lider.rpc("resumen_actividad", { p_desde: "2000-01-01", p_hasta: "2099-12-31" });
    expect(r.data.personas.vis).toBeGreaterThanOrEqual(1);
    expect(JSON.stringify(r.data)).not.toMatch(/NINO-SECRETO|MADRE-SECRETA|CALAMIDAD-SECRETA|FAMILIA-SECRETA/);
  });
});

describe("resumen de actividad", () => {
  let lider: SupabaseClient;
  beforeAll(async () => {
    lider = (await usuario("lider_zona", z1)).c;
    const c = await lider.from("cultos").insert({ zona_id: z1, fecha: "2099-04-04", direccion: "RESUMEN-SECRETO", lat: 10.46, lon: -73.25, hermanos: 7, amigos: 2, ninos: 1, ofrenda: 30000 });
    if (c.error) throw c.error;
    const p = await lider.from("personas").insert({ tipo: "amigo", zona_id: z1, nombre: "PERSONA-RESUMEN", entrego_vida: true });
    if (p.error) throw p.error;
  });
  afterAll(async () => {
    await srv.from("cultos").delete().eq("direccion", "RESUMEN-SECRETO");
    await srv.from("personas").delete().eq("nombre", "PERSONA-RESUMEN");
  });
  const resumen = (c: SupabaseClient) => c.rpc("resumen_actividad", { p_desde: "2099-01-01", p_hasta: "2099-12-31" });
  it("el líder suma su zona y no expone nombres ni direcciones", async () => {
    const r = await resumen(lider);
    expect(r.error).toBeNull();
    expect(r.data.cultos).toMatchObject({ total: 1, hermanos: 7, ofrenda: 30000 });
    expect(JSON.stringify(r.data)).not.toMatch(/RESUMEN-SECRETO|PERSONA-RESUMEN/);
  });
  it("otra zona y otro sector suman cero", async () => {
    const vecino = (await usuario("lider_zona", zVecina)).c;
    expect((await resumen(vecino)).data.cultos.total).toBe(0);
    const otro = (await usuario("coordinador_sector", null, s2)).c;
    const r = await resumen(otro);
    expect(r.data.cultos.total).toBe(0);
    expect(r.data.por_zona.map((z: { numero: number }) => z.numero)).toEqual([4, 5, 6]);
  });
  it("el coordinador del sector lo suma, y la entrega cuenta", async () => {
    const c = (await usuario("coordinador_sector", null, s1)).c;
    // La ficha se registra hoy, así que el rango debe incluir la fecha actual.
    const r = await c.rpc("resumen_actividad", { p_desde: "2000-01-01", p_hasta: "2099-12-31" });
    expect(r.data.cultos.total).toBeGreaterThanOrEqual(1);
    expect(r.data.personas.entregaron).toBeGreaterThanOrEqual(1);
  });
  it("un visitante sin sesión no puede llamarlo", async () => {
    const a = createClient(URL, ANON, { auth: { persistSession: false } });
    expect((await resumen(a)).error).not.toBeNull();
  });
});

describe("casas detectadas y ficha del niño", () => {
  it("un visitante sin sesión no ve las casas ni puede llamar casa_en", async () => {
    const a = createClient(URL, ANON, { auth: { persistSession: false } });
    expect((await a.from("edificios").select("id").limit(1)).data ?? []).toEqual([]);
    expect((await a.rpc("casa_en", { p_lat: 10.4625, p_lon: -73.2585 })).error).not.toBeNull();
  });
  it("al guardar un culto la base de datos guarda el contorno de su casa", async () => {
    const lider = (await usuario("lider_zona", z1)).c;
    const r = await lider.from("cultos").insert({ zona_id: z1, fecha: "2099-05-05", direccion: "CASA-SECRETA", lat: 10.4625, lon: -73.2585, hermanos: 1, amigos: 0, ninos: 0 })
      .select("casa").single();
    expect(r.error).toBeNull();
    expect(r.data!.casa.type).toBe("Polygon");
    await srv.from("cultos").delete().eq("direccion", "CASA-SECRETA");
  });
  it("la ficha del niño se guarda con el hogar y otra zona no la ve", async () => {
    const lider = (await usuario("lider_zona", z1)).c;
    const id = (await lider.rpc("guardar_hogar", {
      p_hogar: { zona_id: z1, familia: "FAMILIA-NINO", direccion: "Calle 1", autorizacion_menores: true },
      p_integrantes: [{ nombre: "NINO-FICHA", edad: 9, parentesco: "Hijo", colegio: "COLEGIO-SECRETO", escuela_dominical: true }],
    })).data;
    const { data } = await srv.from("personas").select("colegio,escuela_dominical").eq("hogar_id", id).single();
    expect(data).toEqual({ colegio: "COLEGIO-SECRETO", escuela_dominical: true });
    const vecino = (await usuario("lider_zona", zVecina)).c;
    expect((await vecino.from("personas").select("id").eq("colegio", "COLEGIO-SECRETO")).data).toEqual([]);
    await srv.from("hogares").delete().eq("familia", "FAMILIA-NINO");
  });
});

describe("registros en la app: editable, asistentes y arreglos", () => {
  const culto = (zona_id: string, c: Record<string, unknown> = {}) => ({
    zona_id, fecha: "2099-02-10", direccion: "CASA-ASISTENTES", lat: 10.46, lon: -73.25,
    hermanos_sin_nombre: 2, amigos_sin_nombre: 1, ninos: 1, ofrenda: 0, ...c,
  });
  const asistentes = [
    { tipo: "hermano", nombre: "HERMANO-SECRETO" },
    { tipo: "amigo", nombre: "AMIGO-ASISTENTE", telefono: "300 123 4567" },
  ];
  type U = { c: SupabaseClient; id: string };
  let lider: U, otroLider: U, coordZona: U, coordSector: U, ajeno: U, cultoId: string;

  beforeAll(async () => {
    lider = await usuario("lider_zona", z1);
    otroLider = await usuario("lider_zona", z1);
    coordZona = await usuario("coordinador_zona", z1);
    coordSector = await usuario("coordinador_sector", null, s1);
    ajeno = await usuario("lider_zona", zVecina);
    const r = await lider.c.rpc("guardar_culto", { p_culto: culto(z1), p_asistentes: asistentes });
    if (r.error) throw r.error;
    cultoId = r.data;
  });
  afterAll(async () => {
    await srv.from("cultos").delete().eq("fecha", "2099-02-10");
    await srv.from("hogares").delete().like("familia", "FAMILIA-REG-%");
    await srv.from("personas").delete().like("nombre", "AMIGO-REG-%");
  });

  it("guardar_culto suma los nombres y los sin nombre, y guarda el autor", async () => {
    const { data } = await srv.from("cultos").select("hermanos,amigos,hermanos_sin_nombre,amigos_sin_nombre,creado_por").eq("id", cultoId).single();
    expect(data).toEqual({ hermanos: 3, amigos: 2, hermanos_sin_nombre: 2, amigos_sin_nombre: 1, creado_por: lider.id });
  });
  it("editable: el autor sí, otro líder de la zona no, las coordinaciones sí y otra zona no ve la fila", async () => {
    const leer = async (u: U) => (await u.c.from("cultos").select("id,editable").eq("id", cultoId)).data;
    expect(await leer(lider)).toEqual([{ id: cultoId, editable: true }]);
    expect(await leer(otroLider)).toEqual([{ id: cultoId, editable: false }]);
    expect(await leer(coordZona)).toEqual([{ id: cultoId, editable: true }]);
    expect(await leer(coordSector)).toEqual([{ id: cultoId, editable: true }]);
    expect(await leer(ajeno)).toEqual([]);
  });
  it("editable también existe en reportes, hogares y personas", async () => {
    expect((await c1.from("reportes").select("editable").eq("id", reporteZ1).single()).data).toEqual({ editable: true });
    for (const t of ["hogares", "personas"]) expect((await lider.c.from(t).select("id,editable").limit(1)).error).toBeNull();
  });
  it("un update directo de los totales (web anterior) recalcula los sin nombre con los nombres guardados", async () => {
    const r = await lider.c.rpc("guardar_culto", { p_culto: culto(z1, { direccion: "CASA-TOTALES" }), p_asistentes: asistentes });
    expect(r.error).toBeNull();
    // 1 hermano y 1 amigo con nombre: el total nuevo menos los nombres, nunca negativo.
    const directo = await lider.c.from("cultos").update({ hermanos: 7, amigos: 0 }).eq("id", r.data)
      .select("hermanos,amigos,hermanos_sin_nombre,amigos_sin_nombre");
    expect(directo.data).toEqual([{ hermanos: 7, amigos: 0, hermanos_sin_nombre: 6, amigos_sin_nombre: 0 }]);
    // Si el update trae también el contador, se respeta lo enviado.
    const ambos = await lider.c.from("cultos").update({ amigos: 4, amigos_sin_nombre: 3 }).eq("id", r.data).select("amigos,amigos_sin_nombre");
    expect(ambos.data).toEqual([{ amigos: 4, amigos_sin_nombre: 3 }]);
  });
  it("guardar_culto que agrega un hermano con nombre deja los contadores cuadrados", async () => {
    const r = await lider.c.rpc("guardar_culto", { p_culto: culto(z1, { direccion: "CASA-AGREGA" }), p_asistentes: asistentes });
    expect(r.error).toBeNull();
    // Mismos sin nombre (2 y 1) y un hermano con nombre más: la lista vieja no debe restar en el trigger.
    const c = await lider.c.rpc("guardar_culto", {
      p_culto: { ...culto(z1, { direccion: "CASA-AGREGA" }), id: r.data },
      p_asistentes: [...asistentes, { tipo: "hermano", nombre: "HERMANO-NUEVO" }],
    });
    expect(c.error).toBeNull();
    const { data } = await srv.from("cultos").select("hermanos,amigos,hermanos_sin_nombre,amigos_sin_nombre").eq("id", r.data).single();
    expect(data).toEqual({ hermanos: 4, amigos: 2, hermanos_sin_nombre: 2, amigos_sin_nombre: 1 });
    expect((await srv.from("culto_asistentes").select("id").eq("culto_id", r.data)).data).toHaveLength(3);
  });
  it("otra zona no lee nombres ni teléfonos de los asistentes", async () => {
    expect((await ajeno.c.from("culto_asistentes").select("nombre").eq("culto_id", cultoId)).data).toEqual([]);
    expect((await lider.c.from("culto_asistentes").select("nombre").eq("culto_id", cultoId)).data).toHaveLength(2);
  });
  it("otro líder de la zona no cambia los asistentes ni corrige con guardar_culto", async () => {
    await otroLider.c.from("culto_asistentes").delete().eq("culto_id", cultoId);
    const ins = await otroLider.c.from("culto_asistentes").insert({ culto_id: cultoId, tipo: "hermano", nombre: "INTRUSO" });
    expect(ins.error).not.toBeNull();
    expect((await srv.from("culto_asistentes").select("id").eq("culto_id", cultoId)).data).toHaveLength(2);
    const r = await otroLider.c.rpc("guardar_culto", { p_culto: { ...culto(z1), id: cultoId }, p_asistentes: [] });
    expect(r.error?.code).toBe("42501");
  });
  it("un hermano con teléfono y un teléfono inválido se rechazan", async () => {
    const a = await lider.c.from("culto_asistentes").insert({ culto_id: cultoId, tipo: "hermano", nombre: "H", telefono: "3001234567" });
    expect(a.error).not.toBeNull();
    const b = await lider.c.from("culto_asistentes").insert({ culto_id: cultoId, tipo: "amigo", nombre: "A", telefono: "12" });
    expect(b.error).not.toBeNull();
  });
  it("corregir sin lista (la web) conserva los nombres y el total cuadra", async () => {
    const r = await lider.c.rpc("guardar_culto", {
      p_culto: { ...culto(z1, { hermanos_sin_nombre: 5, dueno_casa: "DUENO-SECRETO" }), id: cultoId }, p_asistentes: null,
    });
    expect(r.error).toBeNull();
    const { data } = await srv.from("cultos").select("hermanos,amigos,dueno_casa").eq("id", cultoId).single();
    expect(data).toEqual({ hermanos: 6, amigos: 2, dueno_casa: "DUENO-SECRETO" });
    expect((await srv.from("culto_asistentes").select("id").eq("culto_id", cultoId)).data).toHaveLength(2);
  });
  it("un insert sin contadores sin nombre (APK anterior) los toma de los totales", async () => {
    const r = await lider.c.from("cultos").insert({ zona_id: z1, fecha: "2099-02-10", direccion: "CASA-APK-VIEJA", lat: 10.46, lon: -73.25, hermanos: 4, amigos: 2, ninos: 0 })
      .select("hermanos_sin_nombre,amigos_sin_nombre").single();
    expect(r.error).toBeNull();
    expect(r.data).toEqual({ hermanos_sin_nombre: 4, amigos_sin_nombre: 2 });
  });
  it("los cultos anteriores quedaron con los sin nombre iguales a los totales", async () => {
    const { data } = await srv.from("cultos").select("hermanos,amigos,hermanos_sin_nombre,amigos_sin_nombre,culto_asistentes(id)").lt("fecha", "2099-01-01").limit(1000);
    const sinLista = (data ?? []).filter((c) => c.culto_asistentes.length === 0);
    expect(sinLista.every((c) => c.hermanos === c.hermanos_sin_nombre && c.amigos === c.amigos_sin_nombre)).toBe(true);
  });
  it("el autor del hogar corrige un integrante que agregó su coordinador", async () => {
    const h = await lider.c.rpc("guardar_hogar", {
      p_hogar: { zona_id: z1, familia: "FAMILIA-REG-1", direccion: "Calle 2", autorizacion_menores: true }, p_integrantes: [{ nombre: "PADRE", edad: 40 }],
    });
    expect(h.error).toBeNull();
    const agregado = await coordZona.c.from("personas").insert({ tipo: "integrante", hogar_id: h.data, zona_id: z1, nombre: "TIO", edad: 50 }).select("id").single();
    expect(agregado.error).toBeNull();
    const cambio = await lider.c.from("personas").update({ nombre: "TIO CORREGIDO" }).eq("id", agregado.data!.id).select("id,editable");
    expect(cambio.data).toEqual([{ id: agregado.data!.id, editable: true }]);
  });
  it("otro líder de la zona no corrige integrantes del hogar ajeno, ni los que él mismo agregó, y editable lo dice", async () => {
    const h = await lider.c.rpc("guardar_hogar", {
      p_hogar: { zona_id: z1, familia: "FAMILIA-REG-3", direccion: "Calle 4", autorizacion_menores: true }, p_integrantes: [{ nombre: "PADRE", edad: 40 }],
    });
    expect(h.error).toBeNull();
    const padre = (await srv.from("personas").select("id").eq("hogar_id", h.data).single()).data!.id;
    expect((await otroLider.c.from("personas").update({ nombre: "PADRE CAMBIADO" }).eq("id", padre).select("id")).data).toEqual([]);
    // Agregar un integrante a un hogar visible sí se permite, pero después lo corrige quien corrige el hogar.
    const primo = await otroLider.c.from("personas").insert({ tipo: "integrante", hogar_id: h.data, zona_id: z1, nombre: "PRIMO", edad: 20 }).select("id").single();
    expect(primo.error).toBeNull();
    expect((await otroLider.c.from("personas").update({ nombre: "PRIMO CAMBIADO" }).eq("id", primo.data!.id).select("id")).data).toEqual([]);
    expect((await srv.from("personas").select("nombre").eq("hogar_id", h.data).order("nombre")).data).toEqual([{ nombre: "PADRE" }, { nombre: "PRIMO" }]);
    const editables = async (u: U) => ({
      hogar: (await u.c.from("hogares").select("editable").eq("id", h.data).single()).data,
      integrantes: (await u.c.from("personas").select("nombre,editable").eq("hogar_id", h.data).order("nombre")).data,
    });
    expect(await editables(lider)).toEqual({
      hogar: { editable: true }, integrantes: [{ nombre: "PADRE", editable: true }, { nombre: "PRIMO", editable: true }],
    });
    expect(await editables(otroLider)).toEqual({
      hogar: { editable: false }, integrantes: [{ nombre: "PADRE", editable: false }, { nombre: "PRIMO", editable: false }],
    });
  });
  it("se quita un menor y la autorización en el mismo guardar_hogar", async () => {
    const h = await lider.c.rpc("guardar_hogar", {
      p_hogar: { zona_id: z1, familia: "FAMILIA-REG-2", direccion: "Calle 3", autorizacion_menores: true },
      p_integrantes: [{ nombre: "MAMA", edad: 30 }, { nombre: "BEBE", edad: 2 }],
    });
    expect(h.error).toBeNull();
    const { data: ints } = await srv.from("personas").select("id,nombre").eq("hogar_id", h.data);
    const mama = ints!.find((i) => i.nombre === "MAMA")!;
    const r = await lider.c.rpc("guardar_hogar", {
      p_hogar: { id: h.data, zona_id: z1, familia: "FAMILIA-REG-2", direccion: "Calle 3", autorizacion_menores: false },
      p_integrantes: [{ id: mama.id, nombre: "MAMA", edad: 30 }],
    });
    expect(r.error).toBeNull();
    expect((await srv.from("personas").select("nombre").eq("hogar_id", h.data)).data).toEqual([{ nombre: "MAMA" }]);
  });
  it("las visitas siguen al amigo cuando cambia de zona", async () => {
    const p = await admin.from("personas").insert({ tipo: "amigo", zona_id: z1, nombre: "AMIGO-REG-1" }).select("id").single();
    expect(p.error).toBeNull();
    expect((await admin.from("visitas").insert({ persona_id: p.data!.id, zona_id: z1, fecha: "2099-02-10" })).error).toBeNull();
    expect((await admin.from("personas").update({ zona_id: zVecina }).eq("id", p.data!.id)).error).toBeNull();
    expect((await srv.from("visitas").select("zona_id").eq("persona_id", p.data!.id)).data).toEqual([{ zona_id: zVecina }]);
  });
});
