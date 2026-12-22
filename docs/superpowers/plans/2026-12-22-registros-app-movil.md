# Registros en la app móvil, asistentes de cultos y permisos por fila: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Pestaña Registros en la app (tablas por sección con detalle y corrección), dueño y asistentes con nombre en los cultos, dirección que se ubica sola en el mapa, y una sola regla de permisos (`editable`, calculada por la base de datos) para app y web.

**Architecture:** Una migración SQL agrega el campo calculado `editable` por fila, la tabla `culto_asistentes`, la función `guardar_culto` y dos arreglos. La app Flutter lee las filas con `editable` y arma las tablas con funciones puras (`datos/registros.dart`) y un widget genérico (`ui/tabla.dart`). Los cuatro formularios reciben un registro opcional para corregir. La web deja de calcular permisos (`puedeCorregir`) y usa `editable`.

**Tech Stack:** PostgreSQL/Supabase (RLS, PostgREST), Next.js 16 + React 19 + Vitest, Flutter/Dart 3.13 (`supabase_flutter`, `flutter_map`, `flutter_test`).

**Spec:** `docs/superpowers/specs/2026-12-22-registros-app-movil-design.md`

## Global Constraints

- Rama de trabajo: `feat/registros-app-movil`. Cada commit termina con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Migración nueva única: `supabase/migrations/20261222000000_registros_y_asistentes.sql`.
- Las pruebas de seguridad (`npm run test:seguridad`) y de integración (`node scripts/probar-movil.mjs`) corren contra el proyecto Supabase **real** de `.env.local`. Aplicar la migración (`npx supabase db push`) cambia la base de producción: **pedir confirmación al usuario antes**.
- Next.js 16 tiene cambios: antes de tocar código de Next, leer la guía que corresponda en `node_modules/next/dist/docs/` (AGENTS.md).
- Teléfono válido: sin espacios, paréntesis ni guiones, cumple `^(\+?57)?\d{7,10}$`. Mensaje: «Escriba un teléfono de 7 a 10 dígitos».
- Mensajes exactos:
  - permiso: «No tiene permiso para corregir este registro.»;
  - carga fallida: «No se pudieron cargar los registros. Revise el internet.»;
  - dirección sin internet: «No se pudo buscar la dirección. Revise el internet.»;
  - ficha del niño en la web: «No tiene permiso para corregir esta ficha.».
- Hora de Colombia: UTC-5 fijo. Límites de `creado_en`: desde `AAAA-MM-DDT00:00:00-05:00` hasta antes del día siguiente a la misma hora.
- Filas por lotes de 1000. Sugerencias: hasta 8. Dirección automática: 1,5 s después de dejar de escribir, o al salir del campo, solo si no hay punto.
- Eliminar no se agrega a la app.
- Versión de la app: `movil/pubspec.yaml` pasa de `1.0.2+3` a `1.1.0+4`.
- No commitear `.env*`, `movil/android/key.properties` ni `graphify-out/`.

## Mapa de archivos

| Archivo | Qué cambia |
|---|---|
| `supabase/migrations/20261222000000_registros_y_asistentes.sql` | Nuevo: `editable`, política de integrantes, columnas y tabla de asistentes, `guardar_culto`, visitas del amigo, orden de `guardar_hogar` |
| `tests/seguridad/rls.test.ts` | Nuevo bloque de pruebas al final |
| `src/lib/roles.ts`, `src/lib/roles.test.ts` | Sale `puedeCorregir` |
| `src/app/(app)/cultos/[id]/page.tsx` | `editable`, dueño, asistentes, corrección con contadores sin nombre |
| `src/app/(app)/reportes/[id]/page.tsx`, `src/app/(app)/bis/ninos/[id]/page.tsx`, `src/components/hogares/DetalleHogar.tsx`, `src/components/personas/DetallePersona.tsx` | `editable` |
| `src/lib/culto/validar.ts`, `src/lib/culto/validar.test.ts`, `src/components/FormularioCulto.tsx` | Dueño, contadores sin nombre, `guardar_culto` |
| `src/lib/informes/asistentes.ts` (+ test), `datos.ts`, `excel.ts` | Columna Dueño y hoja «Asistentes de cultos» |
| `movil/lib/datos/reglas.dart` | `normalizar`, `Asistente`, `agregarAsistente`, `totalesCulto`, `Sugerencia`, `sugerir`, `debeUbicarSolo`, nueva `validarCulto` |
| `movil/lib/datos/registros.dart` | Nuevo: secciones, columnas, búsqueda, orden, totales y fechas de Colombia (puro) |
| `movil/lib/ui/tabla.dart` | Nuevo: `TablaRegistros` y `FalloCarga` |
| `movil/lib/ui/tema.dart` | `colorSeccion` |
| `movil/lib/ui/campos.dart` | `Campo.foco`; `BotonDireccion` se ubica solo |
| `movil/lib/datos/repositorio.dart` | `SinPermiso`, `registros`, `registro`, `nombresConocidos`, `guardarCulto` por RPC, `corregirPersona`, `guardarReporte(id:)` |
| `movil/lib/pantallas/detalle.dart` | Nuevo: detalle de las cuatro secciones |
| `movil/lib/pantallas/registros.dart` | Nuevo: pestaña Registros |
| `movil/lib/pantallas/principal.dart` | Cuarta pestaña |
| `movil/lib/pantallas/formulario_*.dart` | Registro opcional para corregir; culto con dueño y asistentes |
| `movil/test/registros_test.dart`, `movil/test/tabla_test.dart` | Nuevas |
| `movil/test/reglas_test.dart`, `movil/test/integracion_test.dart` | Ajustes y casos nuevos |
| `movil/pubspec.yaml`, `movil/README.md` | Versión y documentación |

---

### Task 1: Migración y pruebas de seguridad

**Files:**
- Create: `supabase/migrations/20261222000000_registros_y_asistentes.sql`
- Modify: `tests/seguridad/rls.test.ts` (bloque nuevo al final del archivo)

**Interfaces:**
- Produces:
  - columna calculada `editable boolean` en `cultos`, `hogares`, `personas`, `reportes` (se pide con `select=...,editable`);
  - `cultos.dueno_casa text`, `cultos.hermanos_sin_nombre int not null`, `cultos.amigos_sin_nombre int not null`;
  - tabla `culto_asistentes(id, culto_id, tipo 'hermano'|'amigo', nombre, telefono, creado_en)`;
  - `guardar_culto(p_culto jsonb, p_asistentes jsonb) returns uuid`. `p_culto` lleva `id` opcional, `zona_id`, `fecha`, `direccion`, `dueno_casa`, `lat`, `lon`, `precision_m`, `hermanos_sin_nombre`, `amigos_sin_nombre`, `ninos`, `ofrenda`, `hubo_enfermos`, `se_oro_enfermos`, `observaciones`. `p_asistentes` es una lista `[{tipo, nombre, telefono}]`, o `null` para dejar la lista guardada como está (lo usa la web). Error `42501` si no se pudo corregir.

- [ ] **Step 1: Escribir las pruebas que fallan**

Agregar al final de `tests/seguridad/rls.test.ts`:

```ts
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
```

- [ ] **Step 2: Correr las pruebas y ver que fallan**

Run: `npm run test:seguridad -- -t "registros en la app"`
Expected: FAIL. El `beforeAll` cae con un error de PostgREST que dice que no encuentra la función `guardar_culto`. Esta corrida solo lee y escribe filas de prueba de 2099, que se borran al final.

- [ ] **Step 3: Escribir la migración**

Crear `supabase/migrations/20261222000000_registros_y_asistentes.sql`:

```sql
-- Registros en la app: permiso por fila (editable), asistentes con nombre en los cultos y dos arreglos.

-- 1. Campo calculado editable: la misma regla que las políticas de edición.
--    Supabase lo entrega como columna cuando se pide en el select (select=*,editable).
create function editable(c cultos) returns boolean language sql stable set search_path = public as $$
  select puede_corregir(c.zona_id, c.creado_por)
$$;
create function editable(h hogares) returns boolean language sql stable set search_path = public as $$
  select puede_corregir(h.zona_id, h.creado_por)
$$;
create function editable(r reportes) returns boolean language sql stable set search_path = public as $$
  select puede_corregir(r.zona_id, r.creado_por)
$$;
-- Un integrante se corrige con su hogar: cuenta la zona y el autor del hogar.
create function editable(p personas) returns boolean language sql stable set search_path = public as $$
  select case when p.tipo = 'integrante'
    then exists (select 1 from hogares h where h.id = p.hogar_id and puede_corregir(h.zona_id, h.creado_por))
    else puede_corregir(p.zona_id, p.creado_por) end
$$;
revoke execute on function editable(cultos), editable(hogares), editable(reportes), editable(personas) from public, anon;
grant execute on function editable(cultos), editable(hogares), editable(reportes), editable(personas) to authenticated;

-- 2. Los integrantes siguen al hogar, igual que personas_quitar_integrante y editable.
drop policy personas_editar on personas;
create policy personas_editar on personas for update to authenticated
  using (case when tipo = 'integrante'
    then exists (select 1 from hogares h where h.id = hogar_id and puede_corregir(h.zona_id, h.creado_por))
    else puede_corregir(zona_id, creado_por) end)
  with check (case when tipo = 'integrante'
    then exists (select 1 from hogares h where h.id = hogar_id and puede_corregir(h.zona_id, h.creado_por))
    else puede_corregir(zona_id, creado_por) end);

-- 3. Dueño de la casa y asistentes sin nombre. hermanos y amigos siguen siendo los totales.
alter table cultos
  add column dueno_casa text,
  add column hermanos_sin_nombre int check (hermanos_sin_nombre >= 0),
  add column amigos_sin_nombre int check (amigos_sin_nombre >= 0);
-- Los cultos que ya existen no tienen nombres: todo su conteo es sin nombre.
-- Sin triggers, para no tocar actualizado_en ni recalcular la casa de cada culto.
alter table cultos disable trigger user;
update cultos set hermanos_sin_nombre = hermanos, amigos_sin_nombre = amigos;
alter table cultos enable trigger user;
alter table cultos alter column hermanos_sin_nombre set not null, alter column amigos_sin_nombre set not null;

-- La APK anterior inserta sin estos contadores: se toman de los totales.
-- PostgreSQL revisa not null después de los triggers before, así que ese insert no falla.
create function cultos_sin_nombre() returns trigger language plpgsql set search_path = public as $$
begin
  new.hermanos_sin_nombre := coalesce(new.hermanos_sin_nombre, new.hermanos);
  new.amigos_sin_nombre := coalesce(new.amigos_sin_nombre, new.amigos);
  return new;
end $$;
create trigger cultos_sin_nombre before insert on cultos for each row execute function cultos_sin_nombre();

create table culto_asistentes (
  id uuid primary key default gen_random_uuid(),
  culto_id uuid not null references cultos(id) on delete cascade,
  tipo text not null check (tipo in ('hermano','amigo')),
  nombre text not null check (length(trim(nombre)) > 0),
  -- La misma regla de la app: sin espacios ni signos, 7 a 10 dígitos con +57 opcional.
  telefono text check (telefono is null or regexp_replace(telefono, '[\s()-]', '', 'g') ~ '^(\+?57)?\d{7,10}$'),
  creado_en timestamptz not null default now(),
  check (tipo = 'amigo' or telefono is null)
);
create index on culto_asistentes (culto_id);

alter table culto_asistentes enable row level security;
create policy culto_asistentes_leer on culto_asistentes for select to authenticated
  using (exists (select 1 from cultos c where c.id = culto_id and c.zona_id in (select zonas_visibles())));
create policy culto_asistentes_crear on culto_asistentes for insert to authenticated
  with check (exists (select 1 from cultos c where c.id = culto_id and puede_corregir(c.zona_id, c.creado_por)));
create policy culto_asistentes_cambiar on culto_asistentes for update to authenticated
  using (exists (select 1 from cultos c where c.id = culto_id and puede_corregir(c.zona_id, c.creado_por)))
  with check (exists (select 1 from cultos c where c.id = culto_id and puede_corregir(c.zona_id, c.creado_por)));
create policy culto_asistentes_borrar on culto_asistentes for delete to authenticated
  using (exists (select 1 from cultos c where c.id = culto_id and puede_corregir(c.zona_id, c.creado_por)));

-- 4. Guarda el culto con su lista de asistentes en una sola transacción. Sin id crea; con id corrige.
--    p_asistentes null deja la lista guardada como está (la web corrige sin tocar los nombres).
--    security invoker: se aplican las mismas reglas que en un insert o update directo.
create function guardar_culto(p_culto jsonb, p_asistentes jsonb) returns uuid
language plpgsql security invoker set search_path = public as $$
declare
  v_id uuid := nullif(p_culto->>'id', '')::uuid;
  v_h int := 0; v_a int := 0;
  v_hs int := coalesce((p_culto->>'hermanos_sin_nombre')::int, 0);
  v_as int := coalesce((p_culto->>'amigos_sin_nombre')::int, 0);
begin
  if p_asistentes is not null then
    select count(*) filter (where a->>'tipo' = 'hermano'), count(*) filter (where a->>'tipo' = 'amigo') into v_h, v_a
    from jsonb_array_elements(p_asistentes) a;
  elsif v_id is not null then
    select count(*) filter (where tipo = 'hermano'), count(*) filter (where tipo = 'amigo') into v_h, v_a
    from culto_asistentes where culto_id = v_id;
  end if;

  if v_id is null then
    insert into cultos (zona_id, fecha, direccion, dueno_casa, lat, lon, precision_m, hermanos, amigos, ninos,
                        hermanos_sin_nombre, amigos_sin_nombre, ofrenda, hubo_enfermos, se_oro_enfermos, observaciones)
    values ((p_culto->>'zona_id')::uuid, (p_culto->>'fecha')::date, p_culto->>'direccion', nullif(trim(p_culto->>'dueno_casa'), ''),
            (p_culto->>'lat')::float8, (p_culto->>'lon')::float8, round((p_culto->>'precision_m')::numeric)::int,
            v_h + v_hs, v_a + v_as, (p_culto->>'ninos')::int, v_hs, v_as, coalesce((p_culto->>'ofrenda')::bigint, 0),
            coalesce((p_culto->>'hubo_enfermos')::bool, false), coalesce((p_culto->>'se_oro_enfermos')::bool, false),
            nullif(trim(p_culto->>'observaciones'), ''))
    returning id into v_id;
  else
    update cultos set zona_id = (p_culto->>'zona_id')::uuid, fecha = (p_culto->>'fecha')::date, direccion = p_culto->>'direccion',
      dueno_casa = nullif(trim(p_culto->>'dueno_casa'), ''), lat = (p_culto->>'lat')::float8, lon = (p_culto->>'lon')::float8,
      precision_m = round((p_culto->>'precision_m')::numeric)::int, hermanos = v_h + v_hs, amigos = v_a + v_as,
      ninos = (p_culto->>'ninos')::int, hermanos_sin_nombre = v_hs, amigos_sin_nombre = v_as,
      ofrenda = coalesce((p_culto->>'ofrenda')::bigint, 0), hubo_enfermos = coalesce((p_culto->>'hubo_enfermos')::bool, false),
      se_oro_enfermos = coalesce((p_culto->>'se_oro_enfermos')::bool, false), observaciones = nullif(trim(p_culto->>'observaciones'), '')
    where id = v_id;
    if not found then raise exception 'No tiene permiso para corregir este culto' using errcode = '42501'; end if;
  end if;

  if p_asistentes is not null then
    delete from culto_asistentes where culto_id = v_id;
    insert into culto_asistentes (culto_id, tipo, nombre, telefono)
    select v_id, a->>'tipo', trim(a->>'nombre'), nullif(trim(a->>'telefono'), '') from jsonb_array_elements(p_asistentes) a;
  end if;
  return v_id;
end $$;
revoke execute on function guardar_culto(jsonb, jsonb) from public, anon;
grant execute on function guardar_culto(jsonb, jsonb) to authenticated;

-- 5a. Si un amigo cambia de zona, sus visitas lo siguen (como ya pasa con los hogares).
create function personas_zona() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.zona_id <> old.zona_id then
    update visitas set zona_id = new.zona_id where persona_id = new.id;
  end if;
  return new;
end $$;
create trigger personas_zona after update of zona_id on personas for each row execute function personas_zona();

-- 5b. guardar_hogar borra primero los integrantes quitados y después corrige el hogar,
--     para poder quitar un menor y la autorización en el mismo guardado.
create or replace function guardar_hogar(p_hogar jsonb, p_integrantes jsonb) returns uuid
language plpgsql security invoker set search_path = public as $$
declare v_id uuid := nullif(p_hogar->>'id', '')::uuid; v_conservar uuid[]; i jsonb;
begin
  if v_id is null then
    insert into hogares (zona_id, familia, direccion, lat, lon, precision_m, telefono, calamidad, pide_oracion, peticion,
                         atendio, autorizacion_menores, estado_seguimiento, notas, culto_id)
    values ((p_hogar->>'zona_id')::uuid, p_hogar->>'familia', p_hogar->>'direccion', (p_hogar->>'lat')::float8, (p_hogar->>'lon')::float8,
            (p_hogar->>'precision_m')::float8, p_hogar->>'telefono', p_hogar->>'calamidad', coalesce((p_hogar->>'pide_oracion')::bool, false),
            p_hogar->>'peticion', p_hogar->>'atendio', coalesce((p_hogar->>'autorizacion_menores')::bool, false),
            coalesce(p_hogar->>'estado_seguimiento', 'nuevo'), p_hogar->>'notas', nullif(p_hogar->>'culto_id', '')::uuid)
    returning id into v_id;
  else
    select coalesce(array_agg((x->>'id')::uuid), '{}') into v_conservar
    from jsonb_array_elements(p_integrantes) x where nullif(x->>'id', '') is not null;
    delete from personas where hogar_id = v_id and id <> all (v_conservar);

    update hogares set zona_id = (p_hogar->>'zona_id')::uuid, familia = p_hogar->>'familia', direccion = p_hogar->>'direccion',
      lat = (p_hogar->>'lat')::float8, lon = (p_hogar->>'lon')::float8, precision_m = (p_hogar->>'precision_m')::float8,
      telefono = p_hogar->>'telefono', calamidad = p_hogar->>'calamidad', pide_oracion = coalesce((p_hogar->>'pide_oracion')::bool, false),
      peticion = p_hogar->>'peticion', atendio = p_hogar->>'atendio', autorizacion_menores = coalesce((p_hogar->>'autorizacion_menores')::bool, false),
      estado_seguimiento = coalesce(p_hogar->>'estado_seguimiento', 'nuevo'), notas = p_hogar->>'notas'
    where id = v_id;
    if not found then raise exception 'No puede corregir este hogar' using errcode = '42501'; end if;
  end if;

  for i in select * from jsonb_array_elements(p_integrantes) loop
    if nullif(i->>'id', '') is null then
      insert into personas (tipo, hogar_id, zona_id, nombre, edad, parentesco, telefono, enfermo, pide_oracion, peticion, entrego_vida,
                            estado_seguimiento, colegio, grado, salud, talla, escuela_dominical)
      values ('integrante', v_id, (p_hogar->>'zona_id')::uuid, i->>'nombre', (i->>'edad')::int, i->>'parentesco', i->>'telefono',
              coalesce((i->>'enfermo')::bool, false), coalesce((i->>'pide_oracion')::bool, false), i->>'peticion',
              coalesce((i->>'entrego_vida')::bool, false), coalesce(i->>'estado_seguimiento', 'nuevo'),
              i->>'colegio', i->>'grado', i->>'salud', i->>'talla', coalesce((i->>'escuela_dominical')::bool, false));
    else
      update personas set nombre = i->>'nombre', edad = (i->>'edad')::int, parentesco = i->>'parentesco', telefono = i->>'telefono',
        enfermo = coalesce((i->>'enfermo')::bool, false), pide_oracion = coalesce((i->>'pide_oracion')::bool, false), peticion = i->>'peticion',
        entrego_vida = coalesce((i->>'entrego_vida')::bool, false), estado_seguimiento = coalesce(i->>'estado_seguimiento', 'nuevo'),
        colegio = i->>'colegio', grado = i->>'grado', salud = i->>'salud', talla = i->>'talla',
        escuela_dominical = coalesce((i->>'escuela_dominical')::bool, false)
      where id = (i->>'id')::uuid and hogar_id = v_id;
    end if;
  end loop;
  return v_id;
end $$;
```

- [ ] **Step 4: Revisar qué se aplicaría**

Run: `npx supabase db push --dry-run`
Expected: lista solo `20261222000000_registros_y_asistentes.sql` como pendiente.

- [ ] **Step 5: Pedir confirmación y aplicar la migración**

Detenerse y preguntar al usuario: «¿Aplico la migración 20261222000000_registros_y_asistentes.sql en la base de datos de Supabase de producción?». Solo con un sí:

Run: `npx supabase db push`
Expected: `Finished supabase db push.` Si falla en `editable(...)` porque PostgREST no acepta el nombre repetido en cuatro tablas, informar al usuario antes de cambiar nombres. La migración corre en una transacción, así que un fallo no deja nada a medias.

- [ ] **Step 6: Correr todas las pruebas de seguridad**

Run: `npm run test:seguridad`
Expected: PASS, incluidos los bloques que ya existían. «cultos en casas» sigue insertando con `hermanos` y `amigos` directos; el trigger rellena los contadores.

- [ ] **Step 7: Commit**

```bash
git add supabase/migrations/20261222000000_registros_y_asistentes.sql tests/seguridad/rls.test.ts
git commit -m "feat(bd): editable por fila, asistentes de cultos y guardar_culto

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Web: permisos con `editable`

**Files:**
- Modify: `src/lib/roles.ts` (quitar `puedeCorregir`, líneas 23-29, y ajustar el comentario de la línea 3)
- Modify: `src/lib/roles.test.ts` (quitar el `describe("puedeCorregir", ...)` y su import)
- Modify: `src/app/(app)/cultos/[id]/page.tsx:11,15-19,39,91`
- Modify: `src/app/(app)/reportes/[id]/page.tsx:28,84,113`
- Modify: `src/components/hogares/DetalleHogar.tsx:14,24-29,59,127`
- Modify: `src/components/personas/DetallePersona.tsx:12,17-20,45,136`
- Modify: `src/app/(app)/bis/ninos/[id]/page.tsx:10,15-20,39,62,65-73`

**Interfaces:**
- Consumes: la columna `editable` de Task 1.
- Produces: `roles.ts` exporta solo `ETIQUETA_ROL`, `zonasPermitidas` y `eligeZona`.

- [ ] **Step 1: Quitar las pruebas de `puedeCorregir`**

En `src/lib/roles.test.ts`, cambiar el import a `import { eligeZona, zonasPermitidas } from "./roles";` y borrar todo el bloque `describe("puedeCorregir", () => { ... });` (desde la línea 32 hasta su cierre).

- [ ] **Step 2: Quitar `puedeCorregir` de `roles.ts`**

Borrar la función `puedeCorregir` completa. Cambiar el comentario de la línea 3 por:

```ts
// Reflejo en la interfaz de zonas_visibles(). Quién corrige un registro lo dice la base de datos en el campo editable de cada fila.
```

- [ ] **Step 3: Ver que la web ya no compila**

Run: `npx tsc --noEmit`
Expected: FAIL con `Module '"@/lib/roles"' has no exported member 'puedeCorregir'` en los cinco archivos de detalle.

- [ ] **Step 4: Usar `editable` en cada detalle**

En cada archivo: quitar el import de `puedeCorregir`, agregar `editable` al `select` y al tipo, y usar el valor de la fila.

`src/app/(app)/cultos/[id]/page.tsx`:
- al tipo `Culto` agregar `editable: boolean;`;
- el select pasa a `db.from("cultos").select("*,editable")`;
- la línea 91 pasa a `{c.editable && <button className="boton" onClick={() => setEditando(true)}><Pencil size={16} /><span>Corregir</span></button>}`.

`src/app/(app)/reportes/[id]/page.tsx`:
- el select de la línea 84 pasa a `.select("*,editable,zonas(nombre,sector_id),reporte_manzanas(manzana_id,manzanas(codigo)),casos_especiales(tipo,descripcion,estado)")`;
- la línea 113 pasa a `const puedeEditar = r.editable === true;`.

`src/components/hogares/DetalleHogar.tsx`:
- al tipo `Hogar` agregar `editable: boolean;`;
- el select de la línea 59 empieza con `"*,editable,personas(...)"` y deja igual el resto;
- la línea 127 usa `{h.editable && <button ...>}`.

`src/components/personas/DetallePersona.tsx`:
- al tipo `Persona` agregar `editable: boolean;`;
- el select de la línea 45 pasa a `.select("*,editable")`;
- la línea 136 usa `{p.editable && <button ...>}`.

`src/app/(app)/bis/ninos/[id]/page.tsx`:
- al tipo `Nino` agregar `editable: boolean;`;
- el select de la línea 39 pasa a `.select("*,editable,hogares(id,familia,direccion,calamidad,creado_por)")`;
- la línea 62 pasa a:

```ts
  // Corrige la ficha quien puede corregir el hogar; lo calcula la base de datos.
  const editable = n.editable;
```

- `guardarFicha` comprueba que se guardó una fila:

```ts
  async function guardarFicha(e: FormEvent) {
    e.preventDefault();
    const { data, error } = await crearClienteNavegador().from("personas").update({
      colegio: texto(ficha!.colegio), grado: texto(ficha!.grado), salud: texto(ficha!.salud), talla: texto(ficha!.talla),
      escuela_dominical: ficha!.escuela_dominical, estado_seguimiento: ficha!.estado_seguimiento, notas: texto(ficha!.notas),
    }).eq("id", id).select("id");
    // RLS no da error si no deja cambiar la fila: devuelve cero filas.
    const guardada = !error && (data?.length ?? 0) > 0;
    setMensaje(error ? "No se pudo guardar la ficha. Intente de nuevo." : guardada ? "Ficha guardada." : "No tiene permiso para corregir esta ficha.");
    if (guardada) void cargar();
  }
```

Si `perfil` o `usePerfil` quedan sin uso en algún archivo, quitarlos.

- [ ] **Step 5: Verificar**

Run: `npx tsc --noEmit && npm test && npx eslint src && git grep -n puedeCorregir -- src`
Expected: `tsc` sin errores. Vitest pasa con 3 pruebas menos que antes. ESLint no muestra errores nuevos; los 4 errores `react-hooks/set-state-in-effect` que ya existían pueden seguir. `git grep` no encuentra nada.

- [ ] **Step 6: Commit**

```bash
git add src/lib/roles.ts src/lib/roles.test.ts "src/app/(app)/cultos/[id]/page.tsx" "src/app/(app)/reportes/[id]/page.tsx" src/components/hogares/DetalleHogar.tsx src/components/personas/DetallePersona.tsx "src/app/(app)/bis/ninos/[id]/page.tsx"
git commit -m "feat(web): el botón Corregir usa editable de la base de datos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Web: culto con dueño, asistentes y `guardar_culto`

**Files:**
- Modify: `src/lib/culto/validar.ts`, `src/lib/culto/validar.test.ts`
- Modify: `src/components/FormularioCulto.tsx`
- Modify: `src/app/(app)/cultos/[id]/page.tsx`

**Interfaces:**
- Consumes: `guardar_culto` y `culto_asistentes` (Task 1); `c.editable` (Task 2).
- Produces:
  - `DatosCulto` cambia `hermanos`/`amigos` por `hermanos_sin_nombre`/`amigos_sin_nombre` y agrega `dueno_casa: string`;
  - `aFilaCulto(d: DatosCulto, id?: string)` devuelve el `p_culto` de `guardar_culto`;
  - `FormularioCulto` recibe además `conNombre?: { hermanos: number; amigos: number }`.

- [ ] **Step 1: Ajustar las pruebas de `validar.ts`**

En `src/lib/culto/validar.test.ts`:

```ts
const valido = (c: Partial<DatosCulto> = {}): DatosCulto => ({
  ...cultoVacio("z1"), fecha: "2026-11-11", direccion: "Calle 18B # 19-30", lat: 10.46, lon: -73.25, precision_m: 8,
  hermanos_sin_nombre: "12", amigos_sin_nombre: "3", ninos: "4", ofrenda: "50.000", ...c,
});
```

Cambiar la prueba «exige dirección y números enteros»:

```ts
  it("exige dirección y números enteros", () => {
    const e = validarCulto(valido({ direccion: " ", hermanos_sin_nombre: "-1", amigos_sin_nombre: "2.5" }));
    expect(e.direccion).toBeTruthy();
    expect(e.hermanos_sin_nombre).toBeTruthy();
    expect(e.amigos_sin_nombre).toBeTruthy();
  });
```

Reemplazar el `describe("aFilaCulto", ...)`:

```ts
describe("aFilaCulto", () => {
  it("convierte los textos en números y descarta la oración si no hubo enfermos", () => {
    const f = aFilaCulto(valido({ se_oro_enfermos: true }));
    expect(f).toMatchObject({ hermanos_sin_nombre: 12, amigos_sin_nombre: 3, ninos: 4, ofrenda: 50000, se_oro_enfermos: false, observaciones: null, dueno_casa: null });
    expect(f).not.toHaveProperty("id");
  });
  it("lleva el id al corregir y el dueño sin espacios de más", () => {
    expect(aFilaCulto(valido({ dueno_casa: "  Hna. Rosa Pérez " }), "c1")).toMatchObject({ id: "c1", dueno_casa: "Hna. Rosa Pérez" });
  });
});
```

- [ ] **Step 2: Correr y ver que falla**

Run: `npx vitest run src/lib/culto/validar.test.ts`
Expected: FAIL. TypeScript o Vitest señalan que `hermanos_sin_nombre` no existe en `DatosCulto`.

- [ ] **Step 3: Cambiar `validar.ts`**

```ts
export type DatosCulto = {
  zona_id: string; fecha: string; direccion: string; dueno_casa: string; lat: number | null; lon: number | null; precision_m: number | null;
  hermanos_sin_nombre: string; amigos_sin_nombre: string; ninos: string; ofrenda: string;
  hubo_enfermos: boolean; se_oro_enfermos: boolean; observaciones: string;
};
export type ErroresCulto = Partial<Record<keyof DatosCulto | "ubicacion", string>>;

export const cultoVacio = (zona_id = ""): DatosCulto => ({
  zona_id, fecha: new Date().toISOString().slice(0, 10), direccion: "", dueno_casa: "", lat: null, lon: null, precision_m: null,
  hermanos_sin_nombre: "0", amigos_sin_nombre: "0", ninos: "0", ofrenda: "", hubo_enfermos: false, se_oro_enfermos: false, observaciones: "",
});
```

En `validarCulto`, el bucle de enteros pasa a:

```ts
  for (const c of ["hermanos_sin_nombre", "amigos_sin_nombre", "ninos"] as const) if (!entero(d[c])) e[c] = "Escriba un número entero";
```

`aFilaCulto`:

```ts
// Lo que recibe guardar_culto. La base de datos suma los nombres de la lista a los contadores sin nombre.
export function aFilaCulto(d: DatosCulto, id?: string) {
  return {
    ...(id ? { id } : {}),
    zona_id: d.zona_id, fecha: d.fecha, direccion: d.direccion.trim(), dueno_casa: d.dueno_casa.trim() || null,
    lat: d.lat, lon: d.lon, precision_m: d.precision_m,
    hermanos_sin_nombre: +d.hermanos_sin_nombre, amigos_sin_nombre: +d.amigos_sin_nombre, ninos: +d.ninos, ofrenda: pesos(d.ofrenda) ?? 0,
    hubo_enfermos: d.hubo_enfermos, se_oro_enfermos: d.hubo_enfermos && d.se_oro_enfermos,
    observaciones: d.observaciones.trim() || null,
  };
}
```

- [ ] **Step 4: Ver pasar las pruebas de `validar.ts`**

Run: `npx vitest run src/lib/culto/validar.test.ts`
Expected: PASS.

- [ ] **Step 5: `FormularioCulto` guarda con `guardar_culto`**

En `src/components/FormularioCulto.tsx`:

- agregar `User` al import de `lucide-react`;
- cambiar los tipos:

```ts
type Props = { inicial?: DatosCulto; cultoId?: string; conNombre?: { hermanos: number; amigos: number }; alGuardar: (id: string) => void };
type Conteo = "hermanos_sin_nombre" | "amigos_sin_nombre" | "ninos";
```

- desestructurar `conNombre` en la firma: `export default function FormularioCulto({ inicial, cultoId, conNombre, alGuardar }: Props)`;
- reemplazar el bloque que guarda dentro de `enviar` (desde `const db = ...` hasta `alGuardar(r.data.id);`):

```ts
    const db = crearClienteNavegador();
    // Al corregir no se manda la lista (null): los nombres se quedan como están y la base suma los totales.
    const r = await db.rpc("guardar_culto", { p_culto: aFilaCulto(d, cultoId), p_asistentes: cultoId ? null : [] });
    setEnviando(false);
    if (r.error || !r.data) {
      setAviso(r.error?.code === "42501" ? "No tiene permiso para corregir este registro." : "No se pudo guardar. Revise su conexión e intente de nuevo; lo escrito no se ha perdido.");
      return;
    }
    alGuardar(r.data as string);
```

- en el paso 1, antes de `<CampoDireccion ...>`:

```tsx
          <Campo etiqueta="Dueño de la casa (opcional)" icono={<User size={16} />}>
            <input name="dueno_casa" placeholder="Ej: Hna. Rosa Pérez" value={d.dueno_casa} onChange={(e) => poner("dueno_casa", e.target.value)} />
          </Campo>
```

- en el paso 2, los contadores y el aviso de los nombres:

```tsx
          <Paso numero={2} titulo="Asistencia y ofrenda" detalle="Toque − y + para contar" />
          {conNombre && (conNombre.hermanos > 0 || conNombre.amigos > 0) && (
            <p className="tenue" style={{ fontSize: "0.85rem" }}>
              Con nombre en la lista: {conNombre.hermanos} hermanos y {conNombre.amigos} amigos. Los nombres se corrigen desde la app.
            </p>
          )}
          <div className="rejilla-campos rejilla-4">
            {numero("hermanos_sin_nombre", conNombre ? "Hermanos sin nombre" : "Hermanos", <Users size={16} />)}
            {numero("amigos_sin_nombre", conNombre ? "Amigos sin nombre" : "Amigos", <Users size={16} />)}
            {numero("ninos", "Niños", <Baby size={16} />)}
```

(el campo de ofrenda sigue igual);

- los totales y el resumen cuentan los nombres:

```ts
  const hermanos = entero(d.hermanos_sin_nombre) + (conNombre?.hermanos ?? 0);
  const amigos = entero(d.amigos_sin_nombre) + (conNombre?.amigos ?? 0);
  const total = hermanos + amigos + entero(d.ninos);
```

```tsx
          <div><dt>Hermanos</dt><dd>{hermanos}</dd></div>
          <div><dt>Amigos</dt><dd>{amigos}</dd></div>
```

- [ ] **Step 6: Detalle del culto con dueño y asistentes**

En `src/app/(app)/cultos/[id]/page.tsx`:

```ts
type Asistente = { tipo: "hermano" | "amigo"; nombre: string; telefono: string | null };
type Culto = {
  id: string; zona_id: string; creado_por: string; fecha: string; dia_semana: number; direccion: string; dueno_casa: string | null; lat: number; lon: number;
  precision_m: number | null; hermanos: number; amigos: number; ninos: number; hermanos_sin_nombre: number; amigos_sin_nombre: number; ofrenda: number;
  hubo_enfermos: boolean; se_oro_enfermos: boolean; observaciones: string | null; editable: boolean; culto_asistentes: Asistente[];
};

const aDatos = (c: Culto): DatosCulto => ({
  zona_id: c.zona_id, fecha: c.fecha, direccion: c.direccion, dueno_casa: c.dueno_casa ?? "", lat: c.lat, lon: c.lon, precision_m: c.precision_m,
  hermanos_sin_nombre: String(c.hermanos_sin_nombre), amigos_sin_nombre: String(c.amigos_sin_nombre), ninos: String(c.ninos), ofrenda: String(c.ofrenda),
  hubo_enfermos: c.hubo_enfermos, se_oro_enfermos: c.se_oro_enfermos, observaciones: c.observaciones ?? "",
});
```

- el select pasa a `db.from("cultos").select("*,editable,culto_asistentes(tipo,nombre,telefono)")`;
- después de `if (!c) return ...`, calcular las listas:

```ts
  const lista = [...c.culto_asistentes].sort((a, b) => a.nombre.localeCompare(b.nombre, "es"));
  const conNombre = { hermanos: lista.filter((a) => a.tipo === "hermano").length, amigos: lista.filter((a) => a.tipo === "amigo").length };
```

- al corregir: `<FormularioCulto inicial={aDatos(c)} cultoId={c.id} conNombre={conNombre} alGuardar={...} />`;
- las filas de la tabla:

```ts
  const filas: [string, string | number][] = [
    ["Fecha", `${DIAS[c.dia_semana]} ${c.fecha}`], ["Zona", zona?.nombre ?? ""], ["Dueño de la casa", c.dueno_casa ?? "-"], ["Dirección", c.direccion],
    ["Hermanos", `${c.hermanos} (${conNombre.hermanos} con nombre, ${c.hermanos_sin_nombre} sin nombre)`],
    ["Amigos", `${c.amigos} (${conNombre.amigos} con nombre, ${c.amigos_sin_nombre} sin nombre)`],
    ["Niños", c.ninos], ["Ofrenda", formatoPesos(c.ofrenda)],
    ["Enfermos", c.hubo_enfermos ? (c.se_oro_enfermos ? "Sí, se oró por ellos" : "Sí") : "No"],
    ["Ubicación", `${c.lat.toFixed(6)}, ${c.lon.toFixed(6)}${c.precision_m ? ` (±${c.precision_m} m)` : ""}`],
    ["Observaciones", c.observaciones ?? "-"],
  ];
```

- debajo de la tarjeta de `filas`, la lista de asistentes:

```tsx
      {lista.length > 0 && (
        <div className="tarjeta tabla-envoltura">
          <table>
            <thead><tr><th>Asistente</th><th>Tipo</th><th>Teléfono</th></tr></thead>
            <tbody>
              {lista.map((a, n) => (
                <tr key={n}><td>{a.nombre}</td><td>{a.tipo === "hermano" ? "Hermano" : "Amigo"}</td><td>{a.telefono ?? "-"}</td></tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
```

- [ ] **Step 7: Verificar**

Run: `npx tsc --noEmit && npm test && npx eslint src`
Expected: sin errores de tipos, Vitest PASS, ESLint sin errores nuevos.

- [ ] **Step 8: Probar a mano en el navegador**

Run: `npm run dev`. Abrir un culto en `http://localhost:3000/cultos/<id>` con una cuenta que lo pueda corregir.
Expected:
- se ven el dueño y los contadores;
- «Corregir» guarda y el total cambia;
- crear uno en `/cultos/nuevo` funciona.

Detener el servidor al terminar.

- [ ] **Step 9: Commit**

```bash
git add src/lib/culto/validar.ts src/lib/culto/validar.test.ts src/components/FormularioCulto.tsx "src/app/(app)/cultos/[id]/page.tsx"
git commit -m "feat(web): dueño y asistentes del culto; corrección con guardar_culto

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Web: informe en Excel con dueño y asistentes

**Files:**
- Create: `src/lib/informes/asistentes.ts`, `src/lib/informes/asistentes.test.ts`
- Modify: `src/lib/informes/datos.ts:11-14,26-30,68-72,74-95,97-99`
- Modify: `src/lib/informes/excel.ts:17,43-44` y el final del bloque `if (visitas)`

**Interfaces:**
- Produces:
  - `type AsistenteInforme` y `filasAsistentes(a: AsistenteInforme[]): (string | null)[][]` en `asistentes.ts`;
  - `ENCABEZADOS_ASISTENTES`;
  - `DatosInforme.asistentes?: AsistenteInforme[]`.

- [ ] **Step 1: Prueba que falla**

`src/lib/informes/asistentes.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { ENCABEZADOS_ASISTENTES, filasAsistentes, type AsistenteInforme } from "./asistentes";

const culto = (fecha: string) => ({ fecha, direccion: "Calle 1", dueno_casa: "Hna. Rosa", zona_id: "z1", zonas: { nombre: "Zona 1" } });

describe("filasAsistentes", () => {
  it("una fila por asistente, por fecha y luego por nombre", () => {
    const a: AsistenteInforme[] = [
      { tipo: "amigo", nombre: "Luis", telefono: "3001234567", cultos: culto("2026-12-18") },
      { tipo: "hermano", nombre: "Ana", telefono: null, cultos: culto("2026-12-18") },
      { tipo: "hermano", nombre: "Zoe", telefono: null, cultos: culto("2026-12-11") },
    ];
    expect(filasAsistentes(a)).toEqual([
      ["2026-12-11", "Zona 1", "Hna. Rosa", "Calle 1", "Hermano", "Zoe", null],
      ["2026-12-18", "Zona 1", "Hna. Rosa", "Calle 1", "Hermano", "Ana", null],
      ["2026-12-18", "Zona 1", "Hna. Rosa", "Calle 1", "Amigo", "Luis", "3001234567"],
    ]);
    expect(ENCABEZADOS_ASISTENTES).toEqual(["Fecha", "Zona", "Dueño", "Dirección", "Tipo", "Nombre", "Teléfono"]);
  });
});
```

- [ ] **Step 2: Correr y ver que falla**

Run: `npx vitest run src/lib/informes/asistentes.test.ts`
Expected: FAIL con `Failed to resolve import "./asistentes"`.

- [ ] **Step 3: Implementar `asistentes.ts`**

```ts
// Hoja «Asistentes de cultos» del informe. Solo sale si se piden los datos personales.
export type AsistenteInforme = {
  tipo: "hermano" | "amigo"; nombre: string; telefono: string | null;
  cultos: { fecha: string; direccion: string; dueno_casa: string | null; zona_id: string; zonas: { nombre: string } | null } | null;
};

export const ENCABEZADOS_ASISTENTES = ["Fecha", "Zona", "Dueño", "Dirección", "Tipo", "Nombre", "Teléfono"];

export function filasAsistentes(a: AsistenteInforme[]): (string | null)[][] {
  return [...a]
    .sort((x, y) => (x.cultos?.fecha ?? "").localeCompare(y.cultos?.fecha ?? "") || x.nombre.localeCompare(y.nombre, "es"))
    .map((x) => [x.cultos?.fecha ?? "", x.cultos?.zonas?.nombre ?? "", x.cultos?.dueno_casa ?? "", x.cultos?.direccion ?? "",
      x.tipo === "hermano" ? "Hermano" : "Amigo", x.nombre, x.telefono]);
}
```

- [ ] **Step 4: Ver pasar la prueba**

Run: `npx vitest run src/lib/informes/asistentes.test.ts`
Expected: PASS.

- [ ] **Step 5: Cargar los datos y escribir las hojas**

`datos.ts`:
- `import type { AsistenteInforme } from "./asistentes";`;
- `CultoInforme` agrega `dueno_casa: string | null;`;
- `DatosInforme` agrega `asistentes?: AsistenteInforme[];`;
- el select de cultos agrega `dueno_casa`: `"fecha,dia_semana,direccion,dueno_casa,hermanos,..."`;
- declarar `let asistentes: AsistenteInforme[] | undefined;` junto a `personas`, `visitas` y `hogares`;
- dentro de `if (o.incluirPersonas) { ... }`, al final:

```ts
    asistentes = await leerTodo<AsistenteInforme>((a, b) => {
      let c = db.from("culto_asistentes").select("tipo,nombre,telefono,cultos!inner(fecha,direccion,dueno_casa,zona_id,zonas(nombre))")
        .gte("cultos.fecha", o.desde).lte("cultos.fecha", o.hasta);
      if (o.zona) c = c.eq("cultos.zona_id", o.zona);
      return c.order("id").range(a, b);
    });
```

- el `return` agrega `asistentes`.

`excel.ts`:
- `import { ENCABEZADOS_ASISTENTES, filasAsistentes } from "./asistentes";`;
- la firma de `generarExcel` desestructura también `asistentes`;
- hoja Cultos:

```ts
  hoja(libro, "Cultos", ["Fecha", "Día", "Zona", "Dueño", "Dirección", "Hermanos", "Amigos", "Niños", "Ofrenda", "Hubo enfermos", "Se oró", "Observaciones"],
    cultos.map((c) => [c.fecha, DIAS[c.dia_semana], c.zonas?.nombre ?? "", c.dueno_casa, c.direccion, c.hermanos, c.amigos, c.ninos, c.ofrenda, si(c.hubo_enfermos), si(c.se_oro_enfermos), c.observaciones]));
```

- después del bloque `if (visitas) { ... }`:

```ts
  if (asistentes) hoja(libro, "Asistentes de cultos", ENCABEZADOS_ASISTENTES, filasAsistentes(asistentes));
```

- [ ] **Step 6: Verificar**

Run: `npx tsc --noEmit && npm test`
Expected: sin errores de tipos, Vitest PASS. Si `tsc` señala otro lugar que arma `DatosInforme` o `CultoInforme` a mano (por ejemplo `pdf.ts` o una ruta de API), agregar ahí `dueno_casa`.

- [ ] **Step 7: Commit**

```bash
git add src/lib/informes/asistentes.ts src/lib/informes/asistentes.test.ts src/lib/informes/datos.ts src/lib/informes/excel.ts
git commit -m "feat(informes): columna Dueño y hoja Asistentes de cultos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: App: configuración pura de las secciones

**Files:**
- Modify: `movil/lib/datos/reglas.dart` (agregar `normalizar`)
- Create: `movil/lib/datos/registros.dart`
- Create: `movil/test/registros_test.dart`
- Modify: `movil/test/reglas_test.dart` (prueba de `normalizar`)

**Interfaces:**
- Produces (en `registros.dart`):

```dart
enum SeccionRegistro { cultos, bis, amigos, evangelismo }
enum Periodo { mes, anio, todo, rango }
typedef Fila = Map<String, dynamic>;
class Columna { titulo, ancho, numero, lineas: List<String> Function(Fila), orden: Comparable<dynamic> Function(Fila) }
class ConfigSeccion { seccion, titulo, singular, tabla, select, detalle, campoFecha, porCreado, tipo, columnas, textoBusqueda, totales, vacio }
ConfigSeccion configDe(SeccionRegistro s);
List<Fila> buscar(List<Fila> filas, String texto, String Function(Fila) textoDe);
List<Fila> ordenar(List<Fila> filas, Columna c, {required bool descendente});
({String? desde, String? hasta}) rangoDe(Periodo p, DateTime hoy, {String? desde, String? hasta});
String inicioColombia(String fecha); String finColombia(String fecha); String fechaColombia(String instante);
String fechaCorta(String iso); String zonaDe(Fila f); int aEntero(Object? v); String situacion(Fila f);
const diasCortos;
```

- Produces (en `reglas.dart`): `String normalizar(String s)`.

- [ ] **Step 1: Pruebas que fallan**

En `movil/test/reglas_test.dart`, dentro de `group('números y textos', ...)`:

```dart
    test('normalizar quita tildes y mayúsculas', () {
      expect(normalizar('José MUÑOZ Ávila'), 'jose munoz avila');
    });
```

`movil/test/registros_test.dart`:

```dart
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/datos/reglas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cultos = <Fila>[
    {'id': 'a', 'fecha': '2026-12-18', 'dia_semana': 5, 'direccion': 'Calle 17 # 20-15', 'dueno_casa': 'Doña Inés', 'hermanos': 10, 'amigos': 2,
      'ninos': 3, 'ofrenda': 50000, 'editable': true, 'zonas': {'nombre': 'Zona 1'}, 'culto_asistentes': [{'nombre': 'José Pérez'}]},
    {'id': 'b', 'fecha': '2026-12-16', 'dia_semana': 3, 'direccion': 'Carrera 5', 'dueno_casa': null, 'hermanos': 4, 'amigos': 0,
      'ninos': 1, 'ofrenda': 20000, 'editable': false, 'zonas': {'nombre': 'Zona 2'}, 'culto_asistentes': []},
  ];

  group('cultos', () {
    final c = configDe(SeccionRegistro.cultos);
    test('totales: cultos, asistencia y ofrenda', () {
      expect(c.totales(cultos), [('2', 'cultos'), ('20', 'asistentes'), (formatoPesos(70000), 'ofrenda')]);
    });
    test('con dueño muestra dueño y dirección; sin dueño, dirección y zona', () {
      expect(c.columnas[1].lineas(cultos[0]), ['Doña Inés', 'Calle 17 # 20-15 · Zona 1']);
      expect(c.columnas[1].lineas(cultos[1]), ['Carrera 5', 'Zona 2']);
    });
    test('la fecha lleva el día abreviado', () => expect(c.columnas[0].lineas(cultos[0]), ['Vie', '18/12/26']));
    test('busca en dueño y asistentes sin tildes ni mayúsculas', () {
      expect(buscar(cultos, 'jose perez', c.textoBusqueda).map((f) => f['id']), ['a']);
      expect(buscar(cultos, 'INES', c.textoBusqueda).map((f) => f['id']), ['a']);
      expect(buscar(cultos, '  ', c.textoBusqueda), hasLength(2));
    });
    test('ordena por asistencia y al revés', () {
      expect(ordenar(cultos, c.columnas[2], descendente: false).map((f) => f['id']), ['b', 'a']);
      expect(ordenar(cultos, c.columnas[2], descendente: true).map((f) => f['id']), ['a', 'b']);
    });
  });

  group('BIS, amigos y evangelismo', () {
    test('BIS cuenta hogares, integrantes, niños y oración', () {
      final h = <Fila>[
        {'creado_en': '2026-12-19T03:00:00+00:00', 'familia': 'Pérez', 'direccion': 'Calle 1', 'pide_oracion': true, 'estado_seguimiento': 'nuevo',
          'zonas': {'nombre': 'Zona 1'}, 'personas': [{'edad': 40}, {'edad': 8}, {'edad': null}]},
        {'creado_en': '2026-12-20T15:00:00+00:00', 'familia': 'Gómez', 'direccion': 'Calle 2', 'pide_oracion': false, 'estado_seguimiento': 'congregado',
          'zonas': {'nombre': 'Zona 1'}, 'personas': [{'edad': 3}]},
      ];
      final c = configDe(SeccionRegistro.bis);
      expect(c.totales(h), [('2', 'hogares'), ('4', 'integrantes'), ('2', 'niños'), ('1', 'piden oración')]);
      expect(c.columnas[0].lineas(h[0]), ['18/12/26']);
      expect(c.columnas[2].lineas(h[0]), ['3 (1)']);
      expect(c.columnas[3].lineas(h[1]), ['Ya se congrega']);
    });
    test('amigos cuenta entregas, enfermos y oración', () {
      final a = <Fila>[
        {'nombre': 'Ana', 'edad': 30, 'entrego_vida': true, 'pide_oracion': true, 'enfermo': false, 'zonas': {'nombre': 'Zona 1'}},
        {'nombre': 'Luis', 'edad': null, 'entrego_vida': false, 'pide_oracion': false, 'enfermo': true, 'zonas': {'nombre': 'Zona 1'}},
      ];
      final c = configDe(SeccionRegistro.amigos);
      expect(c.totales(a), [('2', 'amigos'), ('1', 'se entregaron'), ('1', 'enfermos'), ('1', 'piden oración')]);
      expect(c.columnas[2].lineas(a[1]), ['-']);
      expect(situacion(a[0]), '✝ 🙏');
    });
    test('evangelismo cuenta las jornadas sin manzanas marcadas', () {
      final r = <Fila>[
        {'fecha_jornada': '2026-12-12', 'responsable_nombre': 'Ana', 'hogares_visitados': 6, 'personas_contactadas': 10, 'zonas': {'nombre': 'Zona 1'}, 'reporte_manzanas': [{'manzana_id': 'm1'}]},
        {'fecha_jornada': '2026-12-05', 'responsable_nombre': 'Luis', 'hogares_visitados': 2, 'personas_contactadas': 3, 'zonas': {'nombre': 'Zona 1'}, 'reporte_manzanas': []},
      ];
      expect(configDe(SeccionRegistro.evangelismo).totales(r), [('2', 'jornadas'), ('8', 'hogares'), ('13', 'personas'), ('1', 'sin manzanas marcadas')]);
    });
  });

  group('fechas de Colombia', () {
    test('rangos del período', () {
      final hoy = DateTime(2026, 12, 22);
      expect(rangoDe(Periodo.mes, hoy), (desde: '2026-12-01', hasta: null));
      expect(rangoDe(Periodo.anio, hoy), (desde: '2026-01-01', hasta: null));
      expect(rangoDe(Periodo.todo, hoy), (desde: null, hasta: null));
      expect(rangoDe(Periodo.rango, hoy, desde: '2026-03-01', hasta: '2026-03-31'), (desde: '2026-03-01', hasta: '2026-03-31'));
    });
    test('límites de creado_en con la hora de Colombia', () {
      expect(inicioColombia('2026-12-31'), '2026-12-31T00:00:00-05:00');
      expect(finColombia('2026-12-31'), '2027-01-01T00:00:00-05:00');
    });
    test('la fecha registrada se lee en hora de Colombia', () {
      expect(fechaColombia('2026-12-19T03:30:00+00:00'), '2026-12-18');
      expect(fechaColombia('2026-12-19T05:00:00.123456+00:00'), '2026-12-19');
    });
  });
}
```

- [ ] **Step 2: Correr y ver que falla**

Run: `cd movil && flutter test test/registros_test.dart test/reglas_test.dart`
Expected: FAIL. No encuentra `package:evangelismo_ipuc/datos/registros.dart` ni `normalizar`.

- [ ] **Step 3: `normalizar` en `reglas.dart`**

Agregar debajo de `telefonoValido`:

```dart
/// Texto en minúsculas y sin tildes, para buscar y comparar nombres.
String normalizar(String s) {
  const con = 'áàäâãéèëêíìïîóòöôõúùüûñç', sin = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    final i = con.indexOf(ch);
    b.write(i < 0 ? ch : sin[i]);
  }
  return b.toString();
}
```

- [ ] **Step 4: Crear `registros.dart`**

```dart
import 'reglas.dart';

/// Secciones de la pestaña Registros y lo que cada una muestra. Todo es puro: se prueba sin internet.
enum SeccionRegistro { cultos, bis, amigos, evangelismo }

enum Periodo { mes, anio, todo, rango }

typedef Fila = Map<String, dynamic>;

/// Una columna de la tabla: título, ancho relativo, si es numérica (va a la derecha),
/// el texto de sus líneas (una o dos) y la clave para ordenar.
class Columna {
  const Columna(this.titulo, {required this.lineas, required this.orden, this.ancho = 1, this.numero = false});
  final String titulo;
  final int ancho;
  final bool numero;
  final List<String> Function(Fila) lineas;
  final Comparable<dynamic> Function(Fila) orden;
}

class ConfigSeccion {
  const ConfigSeccion({
    required this.seccion, required this.titulo, required this.singular, required this.tabla, required this.select,
    required this.detalle, required this.campoFecha, required this.columnas, required this.textoBusqueda,
    required this.totales, required this.vacio, this.porCreado = false, this.tipo,
  });
  final SeccionRegistro seccion;
  final String titulo;
  final String singular;
  final String tabla;
  /// Columnas de la lista, con editable y la zona.
  final String select;
  /// Columnas del detalle, con lo que necesita el formulario para corregir.
  final String detalle;
  final String campoFecha;
  /// Filtra por creado_en con la hora de Colombia en vez de una fecha del registro.
  final bool porCreado;
  /// Valor de personas.tipo, solo para amigos.
  final String? tipo;
  final List<Columna> columnas;
  final String Function(Fila) textoBusqueda;
  /// (valor, etiqueta) de la fila TOTAL.
  final List<(String, String)> Function(List<Fila>) totales;
  final String vacio;
}

int aEntero(Object? v) => (v as num?)?.toInt() ?? 0;
List<Fila> _lista(Object? v) => (v as List? ?? const []).cast<Fila>();
String zonaDe(Fila f) => ((f['zonas'] as Map?)?['nombre'] as String?) ?? '';

const diasCortos = ['', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// "2026-12-18" → "18/12/26".
String fechaCorta(String iso) => '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(2, 4)}';

/// Fecha en Colombia (UTC-5, sin horario de verano) de un instante guardado por la base de datos.
String fechaColombia(String instante) =>
    DateTime.parse(instante).toUtc().subtract(const Duration(hours: 5)).toIso8601String().substring(0, 10);

String inicioColombia(String fecha) => '${fecha}T00:00:00-05:00';

/// Inicio del día siguiente en Colombia: el límite se usa con «menor que».
String finColombia(String fecha) {
  final d = DateTime.utc(int.parse(fecha.substring(0, 4)), int.parse(fecha.substring(5, 7)), int.parse(fecha.substring(8, 10)))
      .add(const Duration(days: 1));
  return '${d.toIso8601String().substring(0, 10)}T00:00:00-05:00';
}

/// Fechas del período, incluidas. null = sin límite.
({String? desde, String? hasta}) rangoDe(Periodo p, DateTime hoy, {String? desde, String? hasta}) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return switch (p) {
    Periodo.mes => (desde: '${hoy.year}-${dos(hoy.month)}-01', hasta: null),
    Periodo.anio => (desde: '${hoy.year}-01-01', hasta: null),
    Periodo.todo => (desde: null, hasta: null),
    Periodo.rango => (desde: desde, hasta: hasta),
  };
}

List<Fila> buscar(List<Fila> filas, String texto, String Function(Fila) textoDe) {
  final t = normalizar(texto.trim());
  return t.isEmpty ? filas : filas.where((f) => normalizar(textoDe(f)).contains(t)).toList();
}

List<Fila> ordenar(List<Fila> filas, Columna c, {required bool descendente}) {
  final r = [...filas]..sort((a, b) => c.orden(a).compareTo(c.orden(b)));
  return descendente ? r.reversed.toList() : r;
}

int _asistencia(Fila f) => aEntero(f['hermanos']) + aEntero(f['amigos']) + aEntero(f['ninos']);
int _ninos(Fila f) => _lista(f['personas']).where((p) => p['edad'] != null && aEntero(p['edad']) < 18).length;
String _plural(int n, String uno, String varios) => n == 1 ? uno : varios;
int _cuantos(List<Fila> filas, String campo) => filas.where((f) => f[campo] == true).length;

/// Íconos de la situación de un amigo: ✝ se entregó, 🙏 pide oración, ✚ enfermo.
String situacion(Fila f) =>
    [if (f['entrego_vida'] == true) '✝', if (f['pide_oracion'] == true) '🙏', if (f['enfermo'] == true) '✚'].join(' ');

Columna _registrado() => Columna('Registrado', ancho: 2,
    lineas: (f) => [fechaCorta(fechaColombia(f['creado_en'] as String))], orden: (f) => f['creado_en'] as String);

final _cultos = ConfigSeccion(
  seccion: SeccionRegistro.cultos, titulo: 'Cultos', singular: 'Culto en casa', tabla: 'cultos', campoFecha: 'fecha',
  select: 'id,zona_id,creado_por,fecha,dia_semana,direccion,dueno_casa,hermanos,amigos,ninos,ofrenda,editable,zonas(nombre),culto_asistentes(nombre)',
  detalle: '*,editable,zonas(nombre),culto_asistentes(id,tipo,nombre,telefono)',
  vacio: 'No hay cultos registrados en este período.',
  columnas: [
    Columna('Fecha', ancho: 2, lineas: (f) => [diasCortos[aEntero(f['dia_semana'])], fechaCorta(f['fecha'] as String)], orden: (f) => f['fecha'] as String),
    Columna('Dueño / dirección', ancho: 5, lineas: (f) {
      final dueno = (f['dueno_casa'] as String?)?.trim() ?? '';
      final dir = f['direccion'] as String;
      return dueno.isEmpty ? [dir, zonaDe(f)] : [dueno, '$dir · ${zonaDe(f)}'];
    }, orden: (f) {
      final dueno = (f['dueno_casa'] as String?)?.trim() ?? '';
      return normalizar(dueno.isEmpty ? f['direccion'] as String : dueno);
    }),
    Columna('Asist.', ancho: 2, numero: true, lineas: (f) => ['${_asistencia(f)}'], orden: _asistencia),
    Columna('Ofrenda', ancho: 3, numero: true, lineas: (f) => [formatoPesos(aEntero(f['ofrenda']))], orden: (f) => aEntero(f['ofrenda'])),
  ],
  textoBusqueda: (f) => [f['direccion'], f['dueno_casa'], for (final a in _lista(f['culto_asistentes'])) a['nombre']].whereType<String>().join(' '),
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'culto', 'cultos')),
    ('${filas.fold(0, (s, f) => s + _asistencia(f))}', 'asistentes'),
    (formatoPesos(filas.fold(0, (s, f) => s + aEntero(f['ofrenda']))), 'ofrenda'),
  ],
);

final _bis = ConfigSeccion(
  seccion: SeccionRegistro.bis, titulo: 'BIS', singular: 'Hogar BIS', tabla: 'hogares', campoFecha: 'creado_en', porCreado: true,
  select: 'id,zona_id,creado_por,creado_en,familia,direccion,pide_oracion,estado_seguimiento,editable,zonas(nombre),personas(edad)',
  detalle: '*,editable,zonas(nombre),visitas(fecha,notas),'
      'personas(id,nombre,edad,parentesco,telefono,enfermo,pide_oracion,peticion,entrego_vida,estado_seguimiento,colegio,grado,salud,talla,escuela_dominical)',
  vacio: 'No hay hogares registrados en este período.',
  columnas: [
    _registrado(),
    Columna('Familia / dirección', ancho: 5, lineas: (f) => [f['familia'] as String, '${f['direccion']} · ${zonaDe(f)}'],
        orden: (f) => normalizar(f['familia'] as String)),
    Columna('Integr.', ancho: 2, numero: true, lineas: (f) => ['${_lista(f['personas']).length} (${_ninos(f)})'],
        orden: (f) => _lista(f['personas']).length),
    Columna('Seguimiento', ancho: 3, lineas: (f) => [estadosSeguimiento[f['estado_seguimiento']] ?? '${f['estado_seguimiento']}'],
        orden: (f) => f['estado_seguimiento'] as String),
  ],
  textoBusqueda: (f) => '${f['familia']} ${f['direccion']}',
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'hogar', 'hogares')),
    ('${filas.fold(0, (s, f) => s + _lista(f['personas']).length)}', 'integrantes'),
    ('${filas.fold(0, (s, f) => s + _ninos(f))}', 'niños'),
    ('${_cuantos(filas, 'pide_oracion')}', 'piden oración'),
  ],
);

final _amigos = ConfigSeccion(
  seccion: SeccionRegistro.amigos, titulo: 'Amigos', singular: 'Amigo', tabla: 'personas', tipo: 'amigo', campoFecha: 'creado_en', porCreado: true,
  select: 'id,zona_id,creado_por,creado_en,nombre,edad,enfermo,pide_oracion,entrego_vida,editable,zonas(nombre)',
  detalle: '*,editable,zonas(nombre),visitas(fecha,notas)',
  vacio: 'No hay amigos registrados en este período.',
  columnas: [
    _registrado(),
    Columna('Nombre / zona', ancho: 5, lineas: (f) => [f['nombre'] as String, zonaDe(f)], orden: (f) => normalizar(f['nombre'] as String)),
    Columna('Edad', ancho: 2, numero: true, lineas: (f) => [f['edad'] == null ? '-' : '${f['edad']}'], orden: (f) => aEntero(f['edad'])),
    Columna('Situación', ancho: 3, lineas: (f) => [situacion(f)],
        orden: (f) => [f['entrego_vida'], f['pide_oracion'], f['enfermo']].where((v) => v == true).length),
  ],
  textoBusqueda: (f) => f['nombre'] as String,
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'amigo', 'amigos')),
    ('${_cuantos(filas, 'entrego_vida')}', 'se entregaron'),
    ('${_cuantos(filas, 'enfermo')}', 'enfermos'),
    ('${_cuantos(filas, 'pide_oracion')}', 'piden oración'),
  ],
);

final _evangelismo = ConfigSeccion(
  seccion: SeccionRegistro.evangelismo, titulo: 'Evangelismo', singular: 'Jornada de evangelismo', tabla: 'reportes', campoFecha: 'fecha_jornada',
  select: 'id,zona_id,creado_por,fecha_jornada,responsable_nombre,direccion,hogares_visitados,personas_contactadas,editable,zonas(nombre),reporte_manzanas(manzana_id)',
  detalle: '*,editable,zonas(nombre),reporte_manzanas(manzana_id),casos_especiales(tipo,descripcion)',
  vacio: 'No hay jornadas registradas en este período.',
  columnas: [
    Columna('Fecha', ancho: 2, lineas: (f) => [fechaCorta(f['fecha_jornada'] as String)], orden: (f) => f['fecha_jornada'] as String),
    Columna('Responsable / zona', ancho: 5, lineas: (f) => [f['responsable_nombre'] as String, zonaDe(f)],
        orden: (f) => normalizar(f['responsable_nombre'] as String)),
    Columna('Hogares', ancho: 2, numero: true, lineas: (f) => ['${aEntero(f['hogares_visitados'])}'], orden: (f) => aEntero(f['hogares_visitados'])),
    Columna('Personas', ancho: 2, numero: true, lineas: (f) => ['${aEntero(f['personas_contactadas'])}'], orden: (f) => aEntero(f['personas_contactadas'])),
  ],
  textoBusqueda: (f) => '${f['responsable_nombre']} ${f['direccion'] ?? ''}',
  totales: (filas) => [
    ('${filas.length}', _plural(filas.length, 'jornada', 'jornadas')),
    ('${filas.fold(0, (s, f) => s + aEntero(f['hogares_visitados']))}', 'hogares'),
    ('${filas.fold(0, (s, f) => s + aEntero(f['personas_contactadas']))}', 'personas'),
    ('${filas.where((f) => _lista(f['reporte_manzanas']).isEmpty).length}', 'sin manzanas marcadas'),
  ],
);

ConfigSeccion configDe(SeccionRegistro s) => switch (s) {
      SeccionRegistro.cultos => _cultos,
      SeccionRegistro.bis => _bis,
      SeccionRegistro.amigos => _amigos,
      SeccionRegistro.evangelismo => _evangelismo,
    };
```

- [ ] **Step 5: Ver pasar las pruebas**

Run: `cd movil && flutter test test/registros_test.dart test/reglas_test.dart`
Expected: PASS.

- [ ] **Step 6: Commit**

```bash
git add movil/lib/datos/registros.dart movil/lib/datos/reglas.dart movil/test/registros_test.dart movil/test/reglas_test.dart
git commit -m "feat(app): secciones de Registros con totales, búsqueda, orden y hora de Colombia

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: App: widget de tabla

**Files:**
- Create: `movil/lib/ui/tabla.dart`
- Create: `movil/test/tabla_test.dart`
- Modify: `movil/lib/ui/tema.dart` (agregar `colorSeccion`)

**Interfaces:**
- Consumes: `Columna`, `Fila`, `ordenar`, `SeccionRegistro` (Task 5).
- Produces:

```dart
class TablaRegistros extends StatefulWidget {
  const TablaRegistros({super.key, required List<Columna> columnas, required List<Fila> filas, required List<(String, String)> totales,
    required void Function(Fila) alTocar, required Future<void> Function() alRecargar, required String vacio, Color color = Colores.navy});
}
class FalloCarga extends StatelessWidget { const FalloCarga({super.key, required VoidCallback alReintentar}); }
Color colorSeccion(SeccionRegistro s); // en tema.dart
```

- [ ] **Step 1: Prueba de widget que falla**

`movil/test/tabla_test.dart`:

```dart
import 'package:evangelismo_ipuc/datos/registros.dart';
import 'package:evangelismo_ipuc/ui/tabla.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final columnas = [
    Columna('Nombre', ancho: 3, lineas: (f) => [f['nombre'] as String, 'zona'], orden: (f) => f['nombre'] as String),
    Columna('Edad', numero: true, lineas: (f) => ['${f['edad']}'], orden: (f) => f['edad'] as int),
  ];
  final filas = <Fila>[
    {'id': '1', 'nombre': 'Ana', 'edad': 30, 'editable': true},
    {'id': '2', 'nombre': 'Beto', 'edad': 20, 'editable': false},
  ];
  double y(WidgetTester t, String texto) => t.getTopLeft(find.text(texto)).dy;

  Future<void> montar(WidgetTester t, List<Fila> filas, void Function(Fila) alTocar) => t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TablaRegistros(columnas: columnas, filas: filas, totales: const [('2', 'amigos')], vacio: 'No hay amigos.',
              alTocar: alTocar, alRecargar: () async {}),
        ),
      ));

  testWidgets('ordena al tocar el encabezado, muestra TOTAL y ✎ solo en lo editable', (t) async {
    Fila? tocada;
    await montar(t, filas, (f) => tocada = f);
    // Por defecto: la primera columna, de mayor a menor.
    expect(y(t, 'Beto'), lessThan(y(t, 'Ana')));
    await t.tap(find.text('Nombre'));
    await t.pump();
    expect(y(t, 'Ana'), lessThan(y(t, 'Beto')));
    // Una columna numérica empieza de mayor a menor; tocarla otra vez invierte.
    await t.tap(find.text('Edad'));
    await t.pump();
    expect(y(t, 'Ana'), lessThan(y(t, 'Beto')));
    await t.tap(find.text('Edad'));
    await t.pump();
    expect(y(t, 'Beto'), lessThan(y(t, 'Ana')));

    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.byIcon(Icons.edit), findsOneWidget);
    await t.tap(find.text('Ana'));
    expect(tocada?['id'], '1');
  });

  testWidgets('sin filas muestra el texto de la sección', (t) async {
    await montar(t, const [], (_) {});
    expect(find.text('No hay amigos.'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Correr y ver que falla**

Run: `cd movil && flutter test test/tabla_test.dart`
Expected: FAIL. No encuentra `package:evangelismo_ipuc/ui/tabla.dart`.

- [ ] **Step 3: `colorSeccion` en `tema.dart`**

Agregar `import '../datos/registros.dart';` y, debajo de `Colores`:

```dart
Color colorSeccion(SeccionRegistro s) => switch (s) {
      SeccionRegistro.cultos => Colores.cultos,
      SeccionRegistro.bis => Colores.vis,
      SeccionRegistro.amigos => Colores.amigos,
      SeccionRegistro.evangelismo => Colores.evangelismo,
    };
```

- [ ] **Step 4: Crear `tabla.dart`**

```dart
import 'package:flutter/material.dart';

import '../datos/registros.dart';
import 'tema.dart';

/// Tabla de registros: encabezado fijo que ordena, fila TOTAL y ✎ en lo que se puede corregir.
/// La segunda línea de cada celda va pequeña, para caber en 360 px sin desplazarse de lado.
class TablaRegistros extends StatefulWidget {
  const TablaRegistros({
    super.key,
    required this.columnas,
    required this.filas,
    required this.totales,
    required this.alTocar,
    required this.alRecargar,
    required this.vacio,
    this.color = Colores.navy,
  });
  final List<Columna> columnas;
  final List<Fila> filas;
  final List<(String, String)> totales;
  final void Function(Fila) alTocar;
  final Future<void> Function() alRecargar;
  final String vacio;
  final Color color;

  @override
  State<TablaRegistros> createState() => _TablaRegistrosState();
}

class _TablaRegistrosState extends State<TablaRegistros> {
  // Por defecto, la fecha (primera columna) con lo más reciente primero.
  int _columna = 0;
  bool _descendente = true;

  void _ordenarPor(int i) => setState(() {
        if (i == _columna) {
          _descendente = !_descendente;
        } else {
          _columna = i;
          _descendente = i == 0 || widget.columnas[i].numero;
        }
      });

  @override
  Widget build(BuildContext context) {
    final filas = ordenar(widget.filas, widget.columnas[_columna], descendente: _descendente);
    return Column(children: [
      Material(
        color: widget.color.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            for (var i = 0; i < widget.columnas.length; i++)
              Expanded(
                flex: widget.columnas[i].ancho,
                child: InkWell(
                  onTap: () => _ordenarPor(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: widget.columnas[i].numero ? MainAxisAlignment.end : MainAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Text(widget.columnas[i].titulo,
                              overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                        ),
                        if (i == _columna) Icon(_descendente ? Icons.arrow_downward : Icons.arrow_upward, size: 14),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 22),
          ]),
        ),
      ),
      Container(
        width: double.infinity,
        color: widget.color.withValues(alpha: 0.14),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Wrap(spacing: 12, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          const Text('TOTAL', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 0.5)),
          for (final (valor, etiqueta) in widget.totales)
            Text.rich(
              TextSpan(children: [TextSpan(text: valor, style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: ' $etiqueta')]),
              style: const TextStyle(fontSize: 12.5),
            ),
        ]),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: widget.alRecargar,
          child: filas.isEmpty
              ? ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(widget.vacio, textAlign: TextAlign.center, style: const TextStyle(color: Colores.tenue)),
                  ),
                ])
              : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: filas.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, n) => _fila(filas[n]),
                ),
        ),
      ),
    ]);
  }

  Widget _fila(Fila f) => InkWell(
        onTap: () => widget.alTocar(f),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            for (final c in widget.columnas)
              Expanded(flex: c.ancho, child: Padding(padding: const EdgeInsets.only(right: 6), child: _celda(c, c.lineas(f)))),
            SizedBox(
              width: 22,
              child: f['editable'] == true ? Icon(Icons.edit, size: 15, color: widget.color, semanticLabel: 'Se puede corregir') : null,
            ),
          ]),
        ),
      );

  Widget _celda(Columna c, List<String> lineas) => Column(
        crossAxisAlignment: c.numero ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(lineas.first, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          if (lineas.length > 1)
            Text(lineas[1], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colores.tenue)),
        ],
      );
}

/// Aviso de carga fallida con botón para reintentar.
class FalloCarga extends StatelessWidget {
  const FalloCarga({super.key, required this.alReintentar});
  final VoidCallback alReintentar;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.wifi_off, size: 40, color: Colores.tenue),
            const SizedBox(height: 12),
            const Text('No se pudieron cargar los registros. Revise el internet.', textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: alReintentar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
          ]),
        ),
      );
}
```

- [ ] **Step 5: Ver pasar la prueba y revisar el análisis**

Run: `cd movil && flutter test test/tabla_test.dart && flutter analyze`
Expected: PASS y `No issues found!`.

- [ ] **Step 6: Commit**

```bash
git add movil/lib/ui/tabla.dart movil/lib/ui/tema.dart movil/test/tabla_test.dart
git commit -m "feat(app): tabla de registros que ordena, con totales y marca de corregir

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: App: detalle de un registro

**Files:**
- Modify: `movil/lib/datos/repositorio.dart` (método `registro`)
- Create: `movil/lib/pantallas/detalle.dart`

**Interfaces:**
- Consumes: `configDe`, `SeccionRegistro`, `Fila`, `zonaDe`, `fechaCorta`, `fechaColombia`, `aEntero` (Task 5); `FalloCarga`, `colorSeccion` (Task 6).
- Produces:
  - `Future<Fila?> Repositorio.registro(SeccionRegistro s, String id)`;
  - `PantallaDetalle({required Sesion sesion, required SeccionRegistro seccion, required String id})`. Task 11 le agrega el botón Corregir.

- [ ] **Step 1: Método `registro` en el repositorio**

Agregar `import 'registros.dart';` y, debajo de `hogares(...)`:

```dart
  /// Un registro con todo lo que muestra su detalle y lo que necesita su formulario para corregirlo.
  /// null si no existe o no está al alcance de la persona.
  Future<Fila?> registro(SeccionRegistro s, String id) {
    final c = configDe(s);
    return db.from(c.tabla).select(c.detalle).eq('id', id).maybeSingle();
  }
```

- [ ] **Step 2: Crear `pantallas/detalle.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/modelos.dart';
import '../datos/registros.dart';
import '../datos/reglas.dart';
import '../ui/campos.dart';
import '../ui/mapa_base.dart';
import '../ui/tabla.dart';
import '../ui/tema.dart';
import 'sesion.dart';

/// Detalle de un registro, en página completa con el color de su sección.
class PantallaDetalle extends StatefulWidget {
  const PantallaDetalle({super.key, required this.sesion, required this.seccion, required this.id});
  final Sesion sesion;
  final SeccionRegistro seccion;
  final String id;
  @override
  State<PantallaDetalle> createState() => _PantallaDetalleState();
}

const _casos = {'enfermo': 'Enfermo', 'sordo': 'Persona sorda', 'consejeria': 'Consejería'};

String _siNo(Object? v) => v == true ? 'Sí' : 'No';
String _o(Object? v) => (v is String && v.trim().isNotEmpty) ? v : '-';
List<Fila> _lista(Object? v) => (v as List? ?? const []).cast<Fila>();

class _PantallaDetalleState extends State<PantallaDetalle> {
  Fila? _r;
  bool _cargado = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.repo.registro(widget.seccion, widget.id);
      if (mounted) setState(() { _r = r; _cargado = true; _error = false; });
    } catch (_) {
      if (mounted) setState(() { _cargado = true; _error = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = configDe(widget.seccion);
    return ConSeccion(
      colorSeccion(widget.seccion),
      Scaffold(
        appBar: AppBar(title: Text(c.singular)),
        body: !_cargado
            ? const Center(child: CircularProgressIndicator())
            : _error
                ? FalloCarga(alReintentar: _cargar)
                : _r == null
                    ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text('Este registro no existe o no tiene permiso para verlo.')))
                    : RefreshIndicator(
                        onRefresh: _cargar,
                        child: ListView(padding: const EdgeInsets.all(16), children: [..._encabezado(_r!), ..._contenido(_r!)]),
                      ),
      ),
    );
  }

  List<Widget> _encabezado(Fila r) => [
        if (r['creado_por'] == widget.sesion.perfil.id) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso('Registrado por usted')),
      ];

  List<Widget> _contenido(Fila r) => switch (widget.seccion) {
        SeccionRegistro.cultos => _culto(r),
        SeccionRegistro.bis => _hogar(r),
        SeccionRegistro.amigos => _amigo(r),
        SeccionRegistro.evangelismo => _jornada(r),
      };

  List<Zona> _zonaDe(Fila r) => widget.sesion.zonas.where((z) => z.id == r['zona_id']).toList();

  Widget _mapa(Fila r) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MapaBase(
          zonas: _zonaDe(r),
          marcador: LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble()),
          casaMarcador: anilloDe(r['casa']),
          alto: 200,
        ),
      );

  Widget _visitas(Fila r) {
    final v = _lista(r['visitas'])..sort((a, b) => (b['fecha'] as String).compareTo(a['fecha'] as String));
    return Seccion('Visitas', icono: Icons.event_available, [
      if (v.isEmpty) const Text('Sin visitas registradas.'),
      for (final x in v) _Dato(fechaCorta(x['fecha'] as String), _o(x['notas'])),
    ]);
  }

  List<Widget> _culto(Fila r) {
    final lista = _lista(r['culto_asistentes'])..sort((a, b) => normalizar(a['nombre'] as String).compareTo(normalizar(b['nombre'] as String)));
    final total = aEntero(r['hermanos']) + aEntero(r['amigos']) + aEntero(r['ninos']);
    return [
      _mapa(r),
      Seccion('La casa', icono: Icons.home, [
        _Dato('Fecha', '${dias[aEntero(r['dia_semana'])]} ${fechaCorta(r['fecha'] as String)}'),
        _Dato('Zona', zonaDe(r)),
        _Dato('Dueño', _o(r['dueno_casa'])),
        _Dato('Dirección', r['direccion'] as String),
      ]),
      Seccion('Asistencia', icono: Icons.groups, detalle: 'Total: $total', [
        _Dato('Hermanos', '${r['hermanos']}'),
        for (final a in lista.where((a) => a['tipo'] == 'hermano')) _Dato('', a['nombre'] as String),
        _Dato('Sin nombre', '${r['hermanos_sin_nombre']}'),
        const Divider(),
        _Dato('Amigos', '${r['amigos']}'),
        for (final a in lista.where((a) => a['tipo'] == 'amigo'))
          _Dato('', a['telefono'] == null ? a['nombre'] as String : '${a['nombre']} · ${a['telefono']}'),
        _Dato('Sin nombre', '${r['amigos_sin_nombre']}'),
        const Divider(),
        _Dato('Niños', '${r['ninos']}'),
        _Dato('Ofrenda', formatoPesos(aEntero(r['ofrenda']))),
      ]),
      Seccion('Enfermos y observaciones', icono: Icons.healing, [
        _Dato('Hubo enfermos', _siNo(r['hubo_enfermos'])),
        if (r['hubo_enfermos'] == true) _Dato('Se oró por ellos', _siNo(r['se_oro_enfermos'])),
        _Dato('Observaciones', _o(r['observaciones'])),
      ]),
    ];
  }

  List<Widget> _hogar(Fila r) => [
        if (r['lat'] != null) _mapa(r),
        Seccion('El hogar', icono: Icons.family_restroom, [
          _Dato('Familia', r['familia'] as String),
          _Dato('Dirección', r['direccion'] as String),
          _Dato('Zona', zonaDe(r)),
          _Dato('Teléfono', _o(r['telefono'])),
          _Dato('Recibió la visita', _o(r['atendio'])),
          _Dato('Registrado', fechaCorta(fechaColombia(r['creado_en'] as String))),
        ]),
        Seccion('Integrantes', icono: Icons.people, [
          for (final p in _lista(r['personas']))
            _Dato(p['nombre'] as String, [if (p['edad'] != null) '${p['edad']} años', if (p['parentesco'] != null) p['parentesco']].join(' · ')),
        ]),
        Seccion('Necesidad y oración', icono: Icons.volunteer_activism, [
          _Dato('Necesidad', _o(r['calamidad'])),
          _Dato('Pide oración', r['pide_oracion'] == true ? _o(r['peticion']) : 'No'),
          _Dato('Seguimiento', estadosSeguimiento[r['estado_seguimiento']] ?? '${r['estado_seguimiento']}'),
          _Dato('Notas', _o(r['notas'])),
        ]),
        _visitas(r),
      ];

  List<Widget> _amigo(Fila r) => [
        if (r['lat'] != null) _mapa(r),
        Seccion('Datos del amigo', icono: Icons.person, [
          _Dato('Nombre', r['nombre'] as String),
          _Dato('Edad', r['edad'] == null ? '-' : '${r['edad']} años'),
          _Dato('Teléfono', _o(r['telefono'])),
          _Dato('Familia', _o(r['familia'])),
          _Dato('Dirección', _o(r['direccion'])),
          _Dato('Zona', zonaDe(r)),
          _Dato('Registrado', fechaCorta(fechaColombia(r['creado_en'] as String))),
        ]),
        Seccion('Situación', icono: Icons.favorite, [
          _Dato('Necesidad', _o(r['calamidad'])),
          _Dato('Enfermo', _siNo(r['enfermo'])),
          _Dato('Pide oración', r['pide_oracion'] == true ? _o(r['peticion']) : 'No'),
          _Dato('Se entregó a Cristo', _siNo(r['entrego_vida'])),
          _Dato('Seguimiento', estadosSeguimiento[r['estado_seguimiento']] ?? '${r['estado_seguimiento']}'),
          _Dato('Notas', _o(r['notas'])),
        ]),
        _visitas(r),
      ];

  List<Widget> _jornada(Fila r) {
    final ids = {for (final m in _lista(r['reporte_manzanas'])) m['manzana_id'] as String};
    final manzanas = widget.sesion.manzanas.where((m) => m.zonaId == r['zona_id']).toList();
    final codigos = manzanas.where((m) => ids.contains(m.id)).map((m) => m.codigo).join(', ');
    final dificultad = r['dificultad'] == 'otra' ? _o(r['dificultad_otra']) : (dificultades[r['dificultad']] ?? '-');
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: MapaBase(zonas: _zonaDe(r), manzanas: manzanas, alcanzadas: ids, seleccion: ids, alto: 220),
      ),
      Seccion('La jornada', icono: Icons.campaign, [
        _Dato('Fecha', fechaCorta(r['fecha_jornada'] as String)),
        _Dato('Responsable', r['responsable_nombre'] as String),
        _Dato('Coordinador', _o(r['coordinador_nombre'])),
        _Dato('Zona', zonaDe(r)),
        _Dato('Dirección', _o(r['direccion'])),
        _Dato('Manzanas', codigos.isEmpty ? 'Sin manzanas marcadas' : codigos),
      ]),
      Seccion('Resultados', icono: Icons.insights, [
        _Dato('Hogares visitados', '${r['hogares_visitados']}'),
        _Dato('Personas contactadas', '${r['personas_contactadas']}'),
        _Dato('Aceptaron visita', '${r['personas_aceptan_visita']}'),
        _Dato('Nombres', _o(r['nombres_visita'])),
        _Dato('Resultado espiritual', _o(r['resultado_espiritual'])),
        _Dato('Niños', r['evangelismo_ninos'] == true ? '${r['ninos_alcanzados'] ?? 0}' : 'No'),
        _Dato('Receptividad', r['receptividad'] == null ? '-' : '${r['receptividad']} de 5'),
        _Dato('Dificultad', dificultad),
        _Dato('Sugerencias', _o(r['sugerencias'])),
      ]),
      Seccion('Casos especiales', icono: Icons.support, [
        if (_lista(r['casos_especiales']).isEmpty) const Text('Ninguno.'),
        for (final c in _lista(r['casos_especiales'])) _Dato(_casos[c['tipo']] ?? '${c['tipo']}', _o(c['descripcion'])),
      ]),
    ];
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta;
  final String valor;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 130, child: Text(etiqueta, style: const TextStyle(color: Colores.tenue, fontSize: 13))),
          Expanded(child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
```

El enum se llama `SeccionRegistro` para no chocar con el widget `Seccion` de `campos.dart`, que este archivo usa.

- [ ] **Step 3: Revisar el análisis**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!`, y todas las pruebas sin internet pasan. `integracion_test.dart` se salta porque no tiene las variables `IPUC_*`.

- [ ] **Step 4: Commit**

```bash
git add movil/lib/datos/repositorio.dart movil/lib/pantallas/detalle.dart
git commit -m "feat(app): detalle de cultos, hogares, amigos y jornadas

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: App: pestaña Registros

**Files:**
- Modify: `movil/lib/datos/repositorio.dart` (método `registros`)
- Create: `movil/lib/pantallas/registros.dart`
- Modify: `movil/lib/pantallas/principal.dart`

**Interfaces:**
- Consumes: `configDe`, `SeccionRegistro`, `Periodo`, `rangoDe`, `inicioColombia`, `finColombia`, `buscar`, `fechaCorta` (Task 5); `TablaRegistros`, `FalloCarga`, `colorSeccion` (Task 6); `PantallaDetalle` (Task 7).
- Produces: `Future<List<Fila>> Repositorio.registros(ConfigSeccion c, {String? desde, String? hasta, String? zona})`; `PantallaRegistros({required Sesion sesion})`.

- [ ] **Step 1: Método `registros` en el repositorio**

```dart
  /// Filas de una sección con su campo editable. Supabase entrega hasta 1000 por consulta:
  /// se piden por lotes hasta completar el período.
  Future<List<Fila>> registros(ConfigSeccion c, {String? desde, String? hasta, String? zona}) async {
    const lote = 1000;
    final filas = <Fila>[];
    for (var a = 0;; a += lote) {
      var q = db.from(c.tabla).select(c.select);
      if (c.tipo != null) q = q.eq('tipo', c.tipo!);
      if (zona != null) q = q.eq('zona_id', zona);
      if (desde != null) q = q.gte(c.campoFecha, c.porCreado ? inicioColombia(desde) : desde);
      if (hasta != null) q = c.porCreado ? q.lt(c.campoFecha, finColombia(hasta)) : q.lte(c.campoFecha, hasta);
      final parte = await q.order(c.campoFecha, ascending: false).order('id').range(a, a + lote - 1);
      filas.addAll(parte);
      if (parte.length < lote) return filas;
    }
  }
```

- [ ] **Step 2: Crear `pantallas/registros.dart`**

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../datos/registros.dart';
import '../ui/tabla.dart';
import '../ui/tema.dart';
import 'detalle.dart';
import 'sesion.dart';

/// Lo que ya se cargó, por sección, en tablas con filtros. Se actualiza en tiempo real.
class PantallaRegistros extends StatefulWidget {
  const PantallaRegistros({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaRegistros> createState() => _PantallaRegistrosState();
}

const _periodos = {Periodo.mes: 'Este mes', Periodo.anio: 'Este año', Periodo.todo: 'Todo', Periodo.rango: 'Rango...'};

class _PantallaRegistrosState extends State<PantallaRegistros> {
  var _seccion = SeccionRegistro.cultos;
  var _periodo = Periodo.anio;
  String? _desde, _hasta, _zona;
  final _buscar = TextEditingController();
  List<Fila>? _filas;
  bool _error = false;
  RealtimeChannel? _canal;
  Timer? _espera;
  // Descarta las respuestas de pedidos viejos (cambio de sección o de filtros a mitad de carga).
  int _pedido = 0;

  ConfigSeccion get _config => configDe(_seccion);

  @override
  void initState() {
    super.initState();
    _escuchar();
    _cargar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    if (_canal != null) widget.sesion.repo.dejarDeEscuchar(_canal!);
    _buscar.dispose();
    super.dispose();
  }

  void _escuchar() {
    if (_canal != null) widget.sesion.repo.dejarDeEscuchar(_canal!);
    _canal = widget.sesion.repo.escuchar(_config.tabla, (_) {
      // Recarga un segundo después del último cambio recibido.
      _espera?.cancel();
      _espera = Timer(const Duration(seconds: 1), _cargar);
    });
  }

  Future<void> _cargar() async {
    final pedido = ++_pedido;
    final r = rangoDe(_periodo, DateTime.now(), desde: _desde, hasta: _hasta);
    try {
      final filas = await widget.sesion.repo.registros(_config, desde: r.desde, hasta: r.hasta, zona: _zona);
      if (mounted && pedido == _pedido) setState(() { _filas = filas; _error = false; });
    } catch (_) {
      if (mounted && pedido == _pedido) setState(() => _error = true);
    }
  }

  void _cambiarSeccion(SeccionRegistro s) {
    if (s == _seccion) return;
    setState(() { _seccion = s; _filas = null; _error = false; });
    _escuchar();
    _cargar();
  }

  void _recargarConFiltros() {
    setState(() { _filas = null; _error = false; });
    _cargar();
  }

  Future<void> _elegirPeriodo(Periodo p) async {
    if (p == Periodo.rango) {
      final hoy = DateTime.now();
      final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: hoy);
      if (r == null) return;
      String iso(DateTime d) => d.toIso8601String().substring(0, 10);
      _desde = iso(r.start);
      _hasta = iso(r.end);
    }
    _periodo = p;
    _recargarConFiltros();
  }

  Future<void> _abrir(Fila fila) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PantallaDetalle(sesion: widget.sesion, seccion: _seccion, id: fila['id'] as String)));
    if (mounted) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion, c = _config, color = colorSeccion(_seccion);
    final filas = _filas == null ? null : buscar(_filas!, _buscar.text, c.textoBusqueda);
    final textoPeriodo = _periodo == Periodo.rango && _desde != null ? '${fechaCorta(_desde!)} – ${fechaCorta(_hasta!)}' : _periodos[_periodo]!;
    return ConSeccion(
      color,
      Scaffold(
        appBar: AppBar(title: const Text('Registros')),
        body: Column(children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(children: [
              for (final x in SeccionRegistro.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: CircleAvatar(backgroundColor: colorSeccion(x), radius: 6),
                    label: Text(configDe(x).titulo),
                    selected: x == _seccion,
                    selectedColor: colorSeccion(x).withValues(alpha: 0.18),
                    onSelected: (_) => _cambiarSeccion(x),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(children: [
              TextField(
                controller: _buscar,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Buscar en ${c.titulo.toLowerCase()}',
                  suffixIcon: _buscar.text.isEmpty
                      ? null
                      : IconButton(tooltip: 'Borrar', icon: const Icon(Icons.clear), onPressed: () => setState(_buscar.clear)),
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.date_range, size: 18, color: Colores.tenue),
                const SizedBox(width: 6),
                DropdownButton<Periodo>(
                  value: _periodo,
                  underline: const SizedBox(),
                  selectedItemBuilder: (_) => [for (final _ in Periodo.values) Center(child: Text(textoPeriodo))],
                  items: [for (final p in Periodo.values) DropdownMenuItem(value: p, child: Text(_periodos[p]!))],
                  onChanged: (p) { if (p != null) _elegirPeriodo(p); },
                ),
                const Spacer(),
                if (s.eligeZona)
                  DropdownButton<String?>(
                    value: _zona,
                    underline: const SizedBox(),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Todas las zonas')),
                      for (final z in s.misZonas) DropdownMenuItem(value: z.id, child: Text(z.nombre)),
                    ],
                    onChanged: (z) { _zona = z; _recargarConFiltros(); },
                  ),
              ]),
            ]),
          ),
          Expanded(
            child: _error
                ? FalloCarga(alReintentar: _recargarConFiltros)
                : filas == null
                    ? const Center(child: CircularProgressIndicator())
                    : TablaRegistros(
                        key: ValueKey(_seccion),
                        columnas: c.columnas,
                        filas: filas,
                        totales: c.totales(filas),
                        vacio: c.vacio,
                        color: color,
                        alTocar: _abrir,
                        alRecargar: _cargar,
                      ),
          ),
        ]),
      ),
    );
  }
}
```

- [ ] **Step 3: Cuarta pestaña en `principal.dart`**

```dart
import 'package:flutter/material.dart';

import 'inicio.dart';
import 'mapa_zona.dart';
import 'ninos.dart';
import 'registros.dart';
import 'sesion.dart';

/// Pantalla principal con barra inferior: Inicio, Mapa, Registros y BIS niños.
class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  int _actual = 0;
  // Mapa, Registros y niños se crean al visitarlos la primera vez, para no cargar todo al entrar.
  final _visitadas = <int>{0};

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _actual, children: [
          PantallaInicio(sesion: widget.sesion),
          _visitadas.contains(1) ? PantallaMapa(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(2) ? PantallaRegistros(sesion: widget.sesion) : const SizedBox(),
          _visitadas.contains(3) ? PantallaNinos(sesion: widget.sesion) : const SizedBox(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _actual,
          onDestinationSelected: (i) => setState(() { _actual = i; _visitadas.add(i); }),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Inicio'),
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Mapa'),
            NavigationDestination(icon: Icon(Icons.table_rows_outlined), selectedIcon: Icon(Icons.table_rows), label: 'Registros'),
            NavigationDestination(icon: Icon(Icons.child_care_outlined), selectedIcon: Icon(Icons.child_care), label: 'BIS niños'),
          ],
        ),
      );
}
```

- [ ] **Step 4: Verificar**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!` y PASS.

- [ ] **Step 5: Probar en el celular o el emulador**

Run: `cd movil && flutter run` con las mismas `--dart-define` que usa `scripts/compilar-apk.mjs`.
Expected:
- la pestaña Registros muestra las cuatro secciones;
- ordenar, buscar, cambiar período y zona, y arrastrar para recargar funcionan;
- tocar una fila abre el detalle.

- [ ] **Step 6: Commit**

```bash
git add movil/lib/datos/repositorio.dart movil/lib/pantallas/registros.dart movil/lib/pantallas/principal.dart
git commit -m "feat(app): pestaña Registros con filtros, totales y tiempo real

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: App: la dirección se ubica sola

**Files:**
- Modify: `movil/lib/datos/reglas.dart` (`debeUbicarSolo`)
- Modify: `movil/lib/ui/campos.dart` (`Campo.foco`, `BotonDireccion`)
- Modify: `movil/lib/pantallas/formulario_hogar.dart:84`, `movil/lib/pantallas/formulario_persona.dart` (llamada a `BotonDireccion`)
- Modify: `movil/test/reglas_test.dart`

**Interfaces:**
- Produces:
  - `bool debeUbicarSolo({required String texto, required bool hayPunto, required String? ultimoBuscado})`;
  - `Campo(..., FocusNode? foco)`;
  - `BotonDireccion({required direccion, required buscar, required alUbicar, bool hayPunto = false, FocusNode? foco})`.

- [ ] **Step 1: Prueba que falla**

En `movil/test/reglas_test.dart`, dentro de `group('números y textos', ...)`:

```dart
    test('la dirección se ubica sola solo sin punto marcado y si cambió el texto', () {
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15', hayPunto: false, ultimoBuscado: null), isTrue);
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15', hayPunto: true, ultimoBuscado: null), isFalse);
      expect(debeUbicarSolo(texto: 'Calle 17 # 20-15 ', hayPunto: false, ultimoBuscado: 'Calle 17 # 20-15'), isFalse);
      expect(debeUbicarSolo(texto: 'Calle', hayPunto: false, ultimoBuscado: null), isFalse);
      expect(debeUbicarSolo(texto: 'Cl 1', hayPunto: false, ultimoBuscado: null), isFalse);
    });
```

- [ ] **Step 2: Correr y ver que falla**

Run: `cd movil && flutter test test/reglas_test.dart`
Expected: FAIL. `debeUbicarSolo` no está definido.

- [ ] **Step 3: Implementar la regla**

En `reglas.dart`:

```dart
/// Si la app debe buscar sola la dirección escrita: no hay punto marcado (GPS o mapa),
/// el texto parece una dirección (5 letras o más, con algún número) y no es lo último que buscó.
bool debeUbicarSolo({required String texto, required bool hayPunto, required String? ultimoBuscado}) {
  final t = texto.trim();
  return !hayPunto && t.length >= 5 && RegExp(r'\d').hasMatch(t) && t != ultimoBuscado?.trim();
}
```

- [ ] **Step 4: Ver pasar la prueba**

Run: `cd movil && flutter test test/reglas_test.dart`
Expected: PASS.

- [ ] **Step 5: `Campo` acepta un `FocusNode`**

En `Campo`, agregar `this.foco` al constructor, `final FocusNode? foco;` y `focusNode: foco,` al `TextField` de su `build` (línea 24).

- [ ] **Step 6: `BotonDireccion` se ubica solo**

Agregar `import 'dart:async';` arriba de `campos.dart` si falta. Reemplazar `BotonDireccion` y su estado:

```dart
/// Busca en el mapa la dirección escrita. Sola, 1,5 s después de dejar de escribir o al salir del campo,
/// si todavía no hay punto marcado. El botón siempre busca y mueve el punto.
class BotonDireccion extends StatefulWidget {
  const BotonDireccion({super.key, required this.direccion, required this.buscar, required this.alUbicar, this.hayPunto = false, this.foco});
  final TextEditingController direccion;
  final Future<({LatLng? punto, String mensaje})> Function(String) buscar;
  final void Function(LatLng) alUbicar;
  /// Ya hay un punto (GPS, mapa o búsqueda anterior): la búsqueda sola no lo mueve.
  final bool hayPunto;
  /// Foco del campo de la dirección, para buscar al pasar al campo siguiente.
  final FocusNode? foco;
  @override
  State<BotonDireccion> createState() => _BotonDireccionState();
}

class _BotonDireccionState extends State<BotonDireccion> {
  bool _buscando = false;
  String? _mensaje;
  bool _bien = false;
  Timer? _espera;
  String? _ultimo;

  @override
  void initState() {
    super.initState();
    widget.direccion.addListener(_alEscribir);
    widget.foco?.addListener(_alCambiarFoco);
  }

  @override
  void dispose() {
    _espera?.cancel();
    widget.direccion.removeListener(_alEscribir);
    widget.foco?.removeListener(_alCambiarFoco);
    super.dispose();
  }

  void _alEscribir() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 1500), _sola);
  }

  void _alCambiarFoco() {
    if (widget.foco!.hasFocus) return;
    _espera?.cancel();
    _sola();
  }

  void _sola() {
    final texto = widget.direccion.text.trim();
    if (!mounted || _buscando || !debeUbicarSolo(texto: texto, hayPunto: widget.hayPunto, ultimoBuscado: _ultimo)) return;
    _buscar(texto, sola: true);
  }

  Future<void> _ubicar() async {
    final texto = widget.direccion.text.trim();
    if (texto.isEmpty) {
      setState(() { _mensaje = 'Escriba primero la dirección.'; _bien = false; });
      return;
    }
    FocusScope.of(context).unfocus();
    await _buscar(texto, sola: false);
  }

  Future<void> _buscar(String texto, {required bool sola}) async {
    _espera?.cancel();
    _ultimo = texto;
    setState(() { _buscando = true; _mensaje = null; });
    try {
      final r = await widget.buscar(texto);
      if (!mounted) return;
      // Si mientras buscaba se marcó el punto con el GPS o el mapa, la búsqueda sola no lo mueve.
      if (r.punto != null && !(sola && widget.hayPunto)) widget.alUbicar(r.punto!);
      setState(() { _mensaje = r.mensaje; _bien = r.punto != null; });
    } catch (_) {
      if (mounted) setState(() { _mensaje = 'No se pudo buscar la dirección. Revise el internet.'; _bien = false; });
    }
    if (mounted) setState(() => _buscando = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OutlinedButton.icon(
            onPressed: _buscando ? null : _ubicar,
            icon: const Icon(Icons.travel_explore),
            label: Text(_buscando ? 'Buscando...' : 'Ubicar esta dirección'),
          ),
          if (_mensaje != null) Aviso(_mensaje!, bien: _bien),
        ]),
      );
}
```

`campos.dart` ya importa `reglas.dart` si usa `telefonoValido` o `esEntero`; si no, agregar `import '../datos/reglas.dart';`.

- [ ] **Step 7: Hogar y Amigo pasan el punto y el foco**

En `formulario_hogar.dart` y `formulario_persona.dart`:
- agregar `final _focoDireccion = FocusNode();` al estado y `@override void dispose() { _focoDireccion.dispose(); super.dispose(); }`;
- el campo de la dirección usa `Campo('Dirección', _c['direccion']!, icono: Icons.place, ayuda: 'Ej: Calle 17 # 20-15', foco: _focoDireccion, error: _errores['direccion'], alCambiar: () => _quitar('direccion'))`. En amigo, conservar la etiqueta y la ayuda que ya tenga ese campo;
- `BotonDireccion(direccion: _c['direccion']!, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion, alUbicar: ...)`, con el mismo `alUbicar` que ya tiene cada uno.

Si `formulario_persona.dart` no tiene `BotonDireccion`, agregarlo justo debajo del campo de dirección, con `alUbicar: _ubicar`.

- [ ] **Step 8: Verificar**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!` y PASS. `formulario_culto.dart` todavía usa `BotonDireccion` sin los parámetros nuevos; tienen valor por defecto, así que compila. Task 10 lo completa.

- [ ] **Step 9: Commit**

```bash
git add movil/lib/datos/reglas.dart movil/lib/ui/campos.dart movil/lib/pantallas/formulario_hogar.dart movil/lib/pantallas/formulario_persona.dart movil/test/reglas_test.dart
git commit -m "feat(app): la dirección escrita se ubica sola en el mapa si no hay punto

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: App: culto con dueño, asistentes, sugerencias y corrección

**Files:**
- Modify: `movil/lib/datos/reglas.dart` (`Asistente`, `agregarAsistente`, `totalesCulto`, `Sugerencia`, `sugerir`, nueva firma de `validarCulto`)
- Modify: `movil/lib/datos/repositorio.dart` (`SinPermiso`, `_conPermiso`, `guardarCulto` por RPC, `nombresConocidos`)
- Modify (reescribir): `movil/lib/pantallas/formulario_culto.dart`
- Modify: `movil/test/reglas_test.dart`, `movil/test/integracion_test.dart` (llamadas a `guardarCulto`)

**Interfaces:**
- Consumes: `guardar_culto`, `culto_asistentes` (Task 1); `normalizar` (Task 5); `BotonDireccion(hayPunto, foco)`, `Campo(foco)` (Task 9).
- Produces:

```dart
class Asistente { Asistente(String tipo, String nombre, {String telefono = ''}); final String tipo; final String nombre; String telefono; Map<String, dynamic> aFila(); }
bool agregarAsistente(List<Asistente> lista, Asistente nuevo);
({int hermanos, int amigos}) totalesCulto(List<Asistente> lista, String hermanosSinNombre, String amigosSinNombre);
class Sugerencia { const Sugerencia(String nombre, {String? telefono}); }
List<Sugerencia> sugerir(List<Sugerencia> conocidos, String texto, {Iterable<String> excluir = const []});
Map<String, String> validarCulto({zonaId, fecha, direccion, ubicacion, hermanosSinNombre, amigosSinNombre, ninos, ofrenda, List<Asistente> asistentes = const []});
class SinPermiso implements Exception { const SinPermiso(); }   // en repositorio.dart
Future<String> Repositorio.guardarCulto(Map<String, dynamic> culto, List<Map<String, dynamic>> asistentes);
Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> Repositorio.nombresConocidos(String zona);
Future<T> Repositorio._conPermiso<T>(Future<T> Function() guardar);
FormularioCulto({required Sesion sesion, Fila? registro})   // registro = la fila de detalle de cultos
```

- [ ] **Step 1: Pruebas que fallan**

En `movil/test/reglas_test.dart`, reemplazar `group('validarCulto', ...)` por:

```dart
  group('validarCulto', () {
    Map<String, String> culto({LatLng? u = const LatLng(1, 1), String hermanos = '12', String fecha = '2026-01-10', List<Asistente> asistentes = const []}) =>
        validarCulto(zonaId: 'z1', fecha: fecha, direccion: 'Calle 1', ubicacion: u, hermanosSinNombre: hermanos, amigosSinNombre: '3',
            ninos: '0', ofrenda: '50.000', asistentes: asistentes);
    test('acepta un culto completo', () => expect(culto(), isEmpty));
    test('exige ubicación, enteros y fecha no futura', () {
      expect(culto(u: null).keys, contains('ubicacion'));
      expect(culto(hermanos: '2.5').keys, contains('hermanos'));
      expect(culto(fecha: '2999-01-01').keys, contains('fecha'));
    });
    test('un teléfono mal escrito se marca antes de guardar', () {
      final e = culto(asistentes: [Asistente('amigo', 'Ana', telefono: '12'), Asistente('amigo', 'Luis'), Asistente('hermano', 'Pedro')]);
      expect(e['a0.telefono'], 'Escriba un teléfono de 7 a 10 dígitos');
      expect(e.keys.where((k) => k.startsWith('a')), ['a0.telefono']);
    });
  });

  group('asistentes del culto', () {
    test('no agrega un nombre repetido del mismo tipo, aunque cambien tildes o mayúsculas', () {
      final l = <Asistente>[];
      expect(agregarAsistente(l, Asistente('hermano', 'José Pérez')), isTrue);
      expect(agregarAsistente(l, Asistente('hermano', '  jose perez ')), isFalse);
      expect(agregarAsistente(l, Asistente('amigo', 'José Pérez')), isTrue);
      expect(agregarAsistente(l, Asistente('amigo', '   ')), isFalse);
      expect(l.map((a) => '${a.tipo}:${a.nombre}'), ['hermano:José Pérez', 'amigo:José Pérez']);
    });
    test('los totales suman la lista y los sin nombre', () {
      final l = [Asistente('hermano', 'A'), Asistente('hermano', 'B'), Asistente('amigo', 'C')];
      expect(totalesCulto(l, '3', '0'), (hermanos: 5, amigos: 1));
      expect(totalesCulto(const [], '', 'x'), (hermanos: 0, amigos: 0));
    });
    test('solo los amigos llevan teléfono', () {
      expect(Asistente('hermano', 'A', telefono: '3001234567').aFila()['telefono'], isNull);
      expect(Asistente('amigo', ' Ana ', telefono: ' 300 123 4567 ').aFila(), {'tipo': 'amigo', 'nombre': 'Ana', 'telefono': '300 123 4567'});
    });
  });

  group('sugerencias de nombres', () {
    final conocidos = [
      const Sugerencia('María Gómez', telefono: '3001112233'), const Sugerencia('maria gomez'), const Sugerencia('Mario Ruiz'),
      for (var n = 0; n < 12; n++) Sugerencia('Marta $n'),
    ];
    test('busca sin tildes, no repite el mismo nombre y no pasa de 8', () {
      final r = sugerir(conocidos, 'MARI');
      expect(r.map((s) => s.nombre), ['María Gómez', 'Mario Ruiz']);
      expect(r.first.telefono, '3001112233');
      expect(sugerir(conocidos, 'mar'), hasLength(8));
    });
    test('no sugiere los que ya están en la lista ni con el campo vacío', () {
      expect(sugerir(conocidos, 'mari', excluir: ['Maria Gomez']).map((s) => s.nombre), ['Mario Ruiz']);
      expect(sugerir(conocidos, '  '), isEmpty);
    });
  });
```

- [ ] **Step 2: Correr y ver que falla**

Run: `cd movil && flutter test test/reglas_test.dart`
Expected: FAIL. No existen `Asistente`, `agregarAsistente`, `totalesCulto`, `Sugerencia`, `sugerir` ni el parámetro `hermanosSinNombre`.

- [ ] **Step 3: Reglas de asistentes en `reglas.dart`**

Reemplazar `validarCulto` y agregar debajo:

```dart
Map<String, String> validarCulto({
  required String? zonaId, required String fecha, required String direccion, required LatLng? ubicacion,
  required String hermanosSinNombre, required String amigosSinNombre, required String ninos, required String ofrenda,
  List<Asistente> asistentes = const [],
}) {
  final e = <String, String>{};
  if (zonaId == null || zonaId.isEmpty) e['zona'] = 'Elija la zona';
  if (fecha.isEmpty) {
    e['fecha'] = 'Elija la fecha del culto';
  } else if (fechaFutura(fecha)) {
    e['fecha'] = 'La fecha no puede ser futura';
  }
  if (direccion.trim().isEmpty) e['direccion'] = 'Escriba la dirección de la casa';
  if (ubicacion == null) e['ubicacion'] = 'Toque «Usar mi ubicación» o marque la casa en el mapa';
  if (!esEntero(hermanosSinNombre)) e['hermanos'] = 'Escriba un número entero';
  if (!esEntero(amigosSinNombre)) e['amigos'] = 'Escriba un número entero';
  if (!esEntero(ninos)) e['ninos'] = 'Escriba un número entero';
  if (pesos(ofrenda) == null) e['ofrenda'] = 'Escriba solo el valor en pesos, por ejemplo 50000';
  // Los errores de cada asistente usan la clave a<n>.telefono, con n su posición en la lista.
  for (var n = 0; n < asistentes.length; n++) {
    final a = asistentes[n];
    if (a.tipo == 'amigo' && a.telefono.trim().isNotEmpty && !telefonoValido(a.telefono)) e['a$n.telefono'] = 'Escriba un teléfono de 7 a 10 dígitos';
  }
  return e;
}

/// Un hermano o un amigo con nombre en un culto. Solo los amigos llevan teléfono (opcional).
class Asistente {
  Asistente(this.tipo, this.nombre, {this.telefono = ''});
  final String tipo;
  final String nombre;
  String telefono;

  Map<String, dynamic> aFila() => {
        'tipo': tipo,
        'nombre': nombre.trim(),
        'telefono': tipo == 'amigo' && telefono.trim().isNotEmpty ? telefono.trim() : null,
      };
}

/// Agrega el nombre si no está ya entre los del mismo tipo (sin tildes ni mayúsculas). Devuelve si lo agregó.
bool agregarAsistente(List<Asistente> lista, Asistente nuevo) {
  final n = normalizar(nuevo.nombre.trim());
  if (n.isEmpty || lista.any((a) => a.tipo == nuevo.tipo && normalizar(a.nombre.trim()) == n)) return false;
  lista.add(Asistente(nuevo.tipo, nuevo.nombre.trim(), telefono: nuevo.telefono));
  return true;
}

/// Hermanos y amigos del culto: los de la lista más los contados sin nombre.
({int hermanos, int amigos}) totalesCulto(List<Asistente> lista, String hermanosSinNombre, String amigosSinNombre) => (
      hermanos: lista.where((a) => a.tipo == 'hermano').length + (int.tryParse(hermanosSinNombre.trim()) ?? 0),
      amigos: lista.where((a) => a.tipo == 'amigo').length + (int.tryParse(amigosSinNombre.trim()) ?? 0),
    );

/// Un nombre ya usado en la zona (asistente de un culto anterior o ficha de amigo).
class Sugerencia {
  const Sugerencia(this.nombre, {this.telefono});
  final String nombre;
  final String? telefono;
}

/// Hasta 8 nombres que contienen lo escrito, sin tildes ni mayúsculas, sin repetir y sin los que ya están en la lista.
List<Sugerencia> sugerir(List<Sugerencia> conocidos, String texto, {Iterable<String> excluir = const []}) {
  final t = normalizar(texto.trim());
  if (t.isEmpty) return const [];
  final fuera = {for (final e in excluir) normalizar(e.trim())};
  final vistos = <String>{};
  final r = <Sugerencia>[];
  for (final s in conocidos) {
    final n = normalizar(s.nombre.trim());
    if (!n.contains(t) || fuera.contains(n) || !vistos.add(n)) continue;
    r.add(s);
    if (r.length == 8) break;
  }
  return r;
}
```

- [ ] **Step 4: Ver pasar las pruebas de reglas**

Run: `cd movil && flutter test test/reglas_test.dart`
Expected: PASS.

- [ ] **Step 5: Repositorio**

En `repositorio.dart`, arriba de la clase:

```dart
/// La base de datos no dejó guardar: el registro no está a su alcance o no lo puede corregir.
class SinPermiso implements Exception {
  const SinPermiso();
}
```

Dentro de la clase, reemplazar `guardarCulto` y agregar:

```dart
  /// Convierte el rechazo de permisos de la base de datos (código 42501) en [SinPermiso].
  Future<T> _conPermiso<T>(Future<T> Function() guardar) async {
    try {
      return await guardar();
    } on PostgrestException catch (e) {
      if (e.code == '42501') throw const SinPermiso();
      rethrow;
    }
  }

  /// Guarda el culto con la lista completa de asistentes en una sola transacción; la base de datos calcula
  /// los totales. Con 'id' en [culto], lo corrige.
  Future<String> guardarCulto(Map<String, dynamic> culto, List<Map<String, dynamic>> asistentes) =>
      _conPermiso(() async => await db.rpc('guardar_culto', params: {'p_culto': culto, 'p_asistentes': asistentes}) as String);

  /// Nombres ya usados en la zona, para sugerirlos: fichas de amigos (con su teléfono) y asistentes de cultos anteriores.
  Future<({List<Sugerencia> hermanos, List<Sugerencia> amigos})> nombresConocidos(String zona) async {
    final r = await Future.wait([
      db.from('personas').select('nombre,telefono').eq('tipo', 'amigo').eq('zona_id', zona).order('creado_en', ascending: false).limit(1000),
      db.from('culto_asistentes').select('tipo,nombre,telefono,cultos!inner(zona_id)').eq('cultos.zona_id', zona)
          .order('creado_en', ascending: false).limit(1000),
    ]);
    Sugerencia s(Map<String, dynamic> f) => Sugerencia(f['nombre'] as String, telefono: f['telefono'] as String?);
    return (
      hermanos: [for (final f in r[1]) if (f['tipo'] == 'hermano') s(f)],
      // Primero las fichas de amigos: suelen tener el teléfono al día.
      amigos: [for (final f in r[0]) s(f), for (final f in r[1]) if (f['tipo'] == 'amigo') s(f)],
    );
  }
```

- [ ] **Step 6: Reescribir `formulario_culto.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../datos/reglas.dart';
import '../datos/repositorio.dart';
import '../ui/campos.dart';
import '../ui/mapa_casa.dart';
import '../ui/pasos.dart';
import '../ui/tema.dart';
import 'sesion.dart';

/// Culto en casa. Con [registro] (la fila del detalle, con sus asistentes) corrige ese culto.
class FormularioCulto extends StatefulWidget {
  const FormularioCulto({super.key, required this.sesion, this.registro});
  final Sesion sesion;
  final Map<String, dynamic>? registro;
  @override
  State<FormularioCulto> createState() => _FormularioCultoState();
}

class _FormularioCultoState extends State<FormularioCulto> {
  final _direccion = TextEditingController();
  final _focoDireccion = FocusNode();
  final _dueno = TextEditingController();
  // Contadores de hermanos y amigos sin nombre; los de la lista se suman aparte.
  final _hermanos = TextEditingController(text: '0');
  final _amigos = TextEditingController(text: '0');
  final _ninos = TextEditingController(text: '0');
  final _ofrenda = TextEditingController();
  final _observaciones = TextEditingController();
  final _asistentes = <Asistente>[];
  ({List<Sugerencia> hermanos, List<Sugerencia> amigos}) _conocidos = (hermanos: const [], amigos: const []);
  late String? _zona = widget.sesion.perfil.zonaId;
  String _fecha = hoyIso();
  LatLng? _ubicacion;
  int? _precision;
  bool _enfermos = false;
  bool _seOro = false;
  bool _gps = false;
  bool _enviando = false;
  String? _aviso;
  Map<String, String> _errores = {};

  bool get _corrigiendo => widget.registro != null;

  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    if (r != null) {
      _zona = r['zona_id'] as String;
      _fecha = r['fecha'] as String;
      _dueno.text = (r['dueno_casa'] as String?) ?? '';
      _direccion.text = r['direccion'] as String;
      _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
      _precision = (r['precision_m'] as num?)?.toInt();
      _hermanos.text = '${r['hermanos_sin_nombre']}';
      _amigos.text = '${r['amigos_sin_nombre']}';
      _ninos.text = '${r['ninos']}';
      _ofrenda.text = '${r['ofrenda']}';
      _enfermos = r['hubo_enfermos'] == true;
      _seOro = r['se_oro_enfermos'] == true;
      _observaciones.text = (r['observaciones'] as String?) ?? '';
      for (final a in (r['culto_asistentes'] as List? ?? const [])) {
        _asistentes.add(Asistente(a['tipo'] as String, a['nombre'] as String, telefono: (a['telefono'] as String?) ?? ''));
      }
    }
    _cargarConocidos();
  }

  @override
  void dispose() {
    _focoDireccion.dispose();
    super.dispose();
  }

  Future<void> _cargarConocidos() async {
    final zona = _zona;
    if (zona == null) return;
    try {
      final c = await widget.sesion.repo.nombresConocidos(zona);
      if (mounted && zona == _zona) setState(() => _conocidos = c);
    } catch (_) {
      // Sin sugerencias: los nombres se pueden escribir igual.
    }
  }

  void _quitar(String c) => setState(() => _errores = {..._errores}..remove(c));

  void _cambiarZona(String? z) {
    if (z == _zona) return;
    setState(() { _zona = z; _errores.remove('zona'); });
    _cargarConocidos();
  }

  void _ubicar(LatLng p, int? precision) {
    final s = widget.sesion;
    final zona = zonaDePunto(s.misZonas, p);
    if (s.eligeZona && zona != null) _cambiarZona(zona.id);
    setState(() {
      _ubicacion = p;
      _precision = precision;
      _aviso = zona?.id == _zona ? null : 'La ubicación queda fuera de ${s.nombreZona(_zona).isEmpty ? 'sus zonas' : s.nombreZona(_zona)}. Verifique el punto antes de guardar.';
      _errores = {..._errores}..remove('ubicacion');
    });
  }

  Future<void> _usarGps() async {
    setState(() => _gps = true);
    final (punto, precision, error) = await ubicacionActual();
    if (!mounted) return;
    setState(() => _gps = false);
    if (punto != null) {
      _ubicar(punto, precision);
    } else {
      avisar(context, error!, error: true);
    }
  }

  void _agregar(String tipo, String nombre, String telefono) {
    if (!agregarAsistente(_asistentes, Asistente(tipo, nombre, telefono: telefono))) {
      if (nombre.trim().isNotEmpty) avisar(context, 'Ese nombre ya está en la lista.');
      return;
    }
    setState(() {});
  }

  void _quitarAsistente(Asistente a) => setState(() {
        _asistentes.remove(a);
        // Los errores de teléfono se numeran por posición: se recalculan al seguir.
        _errores.removeWhere((k, _) => k.startsWith('a'));
      });

  Map<String, String> _validar([Set<String>? campos]) {
    final e = validarCulto(zonaId: _zona, fecha: _fecha, direccion: _direccion.text, ubicacion: _ubicacion,
        hermanosSinNombre: _hermanos.text, amigosSinNombre: _amigos.text, ninos: _ninos.text, ofrenda: _ofrenda.text, asistentes: _asistentes);
    // Solo se marcan los errores del paso que se está revisando.
    setState(() => _errores = campos == null ? e : {for (final k in e.keys) if (campos.contains(k)) k: e[k]!});
    return e;
  }

  Future<void> _guardar() async {
    if (_validar().isNotEmpty) {
      avisar(context, 'Revise los campos marcados', error: true);
      return;
    }
    String? o(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    setState(() => _enviando = true);
    try {
      await widget.sesion.repo.guardarCulto({
        if (_corrigiendo) 'id': widget.registro!['id'],
        'zona_id': _zona, 'fecha': _fecha, 'direccion': _direccion.text.trim(), 'dueno_casa': o(_dueno),
        'lat': _ubicacion!.latitude, 'lon': _ubicacion!.longitude, 'precision_m': _precision,
        'hermanos_sin_nombre': int.parse(_hermanos.text.trim()), 'amigos_sin_nombre': int.parse(_amigos.text.trim()),
        'ninos': int.parse(_ninos.text.trim()), 'ofrenda': pesos(_ofrenda.text) ?? 0,
        'hubo_enfermos': _enfermos, 'se_oro_enfermos': _enfermos && _seOro, 'observaciones': o(_observaciones),
      }, [for (final a in _asistentes) a.aFila()]);
      if (!mounted) return;
      avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Culto guardado. Ya aparece en el mapa.');
      Navigator.of(context).pop(true);
    } on SinPermiso {
      if (mounted) avisar(context, 'No tiene permiso para corregir este registro.', error: true);
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo guardar. Revise el internet; lo escrito no se ha perdido.', error: true);
    }
    if (mounted) setState(() => _enviando = false);
  }

  ({int hermanos, int amigos}) get _totales => totalesCulto(_asistentes, _hermanos.text, _amigos.text);
  int get _total => _totales.hermanos + _totales.amigos + (int.tryParse(_ninos.text.trim()) ?? 0);

  Widget _filaAsistente(Asistente a) {
    final n = _asistentes.indexOf(a);
    return Padding(
      key: ObjectKey(a),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(padding: EdgeInsets.only(top: 12), child: Icon(Icons.person, size: 18)),
        const SizedBox(width: 8),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 12), child: Text(a.nombre, style: const TextStyle(fontWeight: FontWeight.w600)))),
        if (a.tipo == 'amigo')
          SizedBox(
            width: 150,
            child: TextFormField(
              initialValue: a.telefono,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: 'Teléfono (opcional)', isDense: true, errorText: _errores['a$n.telefono'], errorMaxLines: 2),
              onChanged: (v) { a.telefono = v; if (_errores.containsKey('a$n.telefono')) _quitar('a$n.telefono'); },
            ),
          ),
        IconButton(tooltip: 'Quitar', icon: const Icon(Icons.close), onPressed: () => _quitarAsistente(a)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sesion;
    final hermanos = _asistentes.where((a) => a.tipo == 'hermano').toList();
    final amigos = _asistentes.where((a) => a.tipo == 'amigo').toList();
    return ConSeccion(
      Colores.cultos,
      FormularioPorPasos(
        titulo: _corrigiendo ? 'Corregir culto' : 'Culto en casa',
        textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar culto',
        enviando: _enviando,
        validar: _validar,
        guardar: _guardar,
        pasos: [
          Paso('La casa', campos: const {'fecha', 'zona', 'direccion', 'ubicacion'}, () => [
                Seccion('¿Dónde fue el culto?', icono: Icons.home, [
                  SelectorFecha(etiqueta: 'Fecha del culto', valor: _fecha, error: _errores['fecha'], alCambiar: (f) => setState(() { _fecha = f; _errores.remove('fecha'); })),
                  SelectorZona(zonas: s.misZonas, valor: _zona, puedeElegir: s.eligeZona, error: _errores['zona'], alCambiar: _cambiarZona),
                  Campo('Nombre del dueño de la casa (opcional)', _dueno, icono: Icons.person, ayuda: 'Ej: Hna. Rosa Pérez'),
                  Campo('Dirección de la casa', _direccion, icono: Icons.place, foco: _focoDireccion, error: _errores['direccion'],
                      ayuda: 'Ej: Calle 18B # 19-30', alCambiar: () => _quitar('direccion')),
                  BotonDireccion(direccion: _direccion, buscar: s.repo.ubicarDireccion, hayPunto: _ubicacion != null, foco: _focoDireccion,
                      alUbicar: (p) => _ubicar(p, null)),
                  BotonUbicacion(buscando: _gps, ubicacion: _ubicacion, precision: _precision, alTocar: _usarGps, error: _errores['ubicacion']),
                  MapaConCasa(repo: s.repo, zonas: s.misZonas, marcador: _ubicacion, alTocar: (p) => _ubicar(p, null)),
                  if (_aviso != null) Aviso(_aviso!, bien: false),
                ]),
              ]),
          Paso('Asistencia · $_total', campos: {'hermanos', 'amigos', 'ninos', 'ofrenda', for (var n = 0; n < _asistentes.length; n++) 'a$n.telefono'}, () => [
                if (_ubicacion != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso('Casa ubicada · ${_direccion.text.trim()}')),
                Seccion('Hermanos', icono: Icons.people, detalle: 'Con nombre: ${hermanos.length} · Total: ${_totales.hermanos}', [
                  _NuevoNombre(etiqueta: 'Nombre del hermano', conocidos: _conocidos.hermanos, excluir: [for (final a in hermanos) a.nombre],
                      alAgregar: (nombre, _) => _agregar('hermano', nombre, '')),
                  for (final a in hermanos) _filaAsistente(a),
                  Contador('Hermanos sin nombre', _hermanos, error: _errores['hermanos'], alCambiar: () { _quitar('hermanos'); setState(() {}); }),
                ]),
                Seccion('Amigos', icono: Icons.emoji_people, detalle: 'Con nombre: ${amigos.length} · Total: ${_totales.amigos}', [
                  _NuevoNombre(etiqueta: 'Nombre del amigo', conocidos: _conocidos.amigos, excluir: [for (final a in amigos) a.nombre],
                      alAgregar: (nombre, telefono) => _agregar('amigo', nombre, telefono)),
                  for (final a in amigos) _filaAsistente(a),
                  Contador('Amigos sin nombre', _amigos, error: _errores['amigos'], alCambiar: () { _quitar('amigos'); setState(() {}); }),
                ]),
                Seccion('Niños y ofrenda', icono: Icons.child_care, [
                  Contador('Niños', _ninos, error: _errores['ninos'], alCambiar: () { _quitar('ninos'); setState(() {}); }),
                  Campo('Ofrenda (pesos)', _ofrenda, numero: true, icono: Icons.payments, ayuda: 'Ej: 50000', error: _errores['ofrenda'], alCambiar: () => _quitar('ofrenda')),
                ]),
              ]),
          Paso('Enfermos', () => [
                Seccion('Enfermos y observaciones', icono: Icons.healing, [
                  SiNo('¿Hubo personas enfermas?', _enfermos, (v) => setState(() { _enfermos = v; if (!v) _seOro = false; })),
                  if (_enfermos) SiNo('¿Se oró por ellas?', _seOro, (v) => setState(() => _seOro = v)),
                  Campo('Observaciones (opcional)', _observaciones, lineas: 3),
                ]),
                Resumen([
                  ('Dueño', _dueno.text.trim().isEmpty ? '-' : _dueno.text.trim()),
                  ('Personas', '$_total'),
                  ('Ofrenda', formatoPesos(pesos(_ofrenda.text) ?? 0)),
                  ('Zona', s.nombreZona(_zona)),
                ]),
              ]),
        ],
      ),
    );
  }
}

/// Campo para escribir un nombre, con sugerencias de los ya usados en la zona y botón + para agregarlo.
class _NuevoNombre extends StatefulWidget {
  const _NuevoNombre({required this.etiqueta, required this.conocidos, required this.excluir, required this.alAgregar});
  final String etiqueta;
  final List<Sugerencia> conocidos;
  final List<String> excluir;
  final void Function(String nombre, String telefono) alAgregar;
  @override
  State<_NuevoNombre> createState() => _NuevoNombreState();
}

class _NuevoNombreState extends State<_NuevoNombre> {
  TextEditingController? _campo;

  void _agregar(String nombre, [String? telefono]) {
    if (nombre.trim().isEmpty) return;
    widget.alAgregar(nombre.trim(), telefono ?? '');
    // Autocomplete escribe la opción elegida en el campo después de avisar: se limpia en el cuadro siguiente.
    WidgetsBinding.instance.addPostFrameCallback((_) => _campo?.clear());
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Autocomplete<Sugerencia>(
          displayStringForOption: (s) => s.nombre,
          optionsBuilder: (v) => sugerir(widget.conocidos, v.text, excluir: widget.excluir),
          onSelected: (s) => _agregar(s.nombre, s.telefono),
          fieldViewBuilder: (context, campo, foco, _) {
            _campo = campo;
            return TextField(
              controller: campo,
              focusNode: foco,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.etiqueta,
                prefixIcon: const Icon(Icons.person_add_alt),
                suffixIcon: IconButton(tooltip: 'Agregar', icon: const Icon(Icons.add_circle), onPressed: () => _agregar(campo.text)),
              ),
              onSubmitted: _agregar,
            );
          },
        ),
      );
}
```

Si `SelectorZona.alCambiar` no acepta `void Function(String?)`, envolver: `alCambiar: (z) => _cambiarZona(z)`.

- [ ] **Step 7: Ajustar las llamadas en `integracion_test.dart`**

Las tres llamadas a `guardarCulto` pasan los contadores sin nombre y una lista vacía:

- primera prueba:

```dart
    final idCulto = await lider.guardarCulto({
      'zona_id': perfil.zonaId, 'fecha': DateTime.now().toIso8601String().substring(0, 10), 'direccion': '$marca casa',
      'lat': centro.latitude, 'lon': centro.longitude, 'hermanos_sin_nombre': 9, 'amigos_sin_nombre': 2, 'ninos': 1, 'ofrenda': 25000,
      'hubo_enfermos': false, 'se_oro_enfermos': false,
    }, const []);
```

(conservar lo que siga después en esa misma llamada);

- «un líder no puede registrar en otra zona»:

```dart
    await expectLater(
      lider.guardarCulto({'zona_id': env['IPUC_OTRA_ZONA'], 'fecha': '2026-01-01', 'direccion': '$marca ajena', 'lat': 10.46, 'lon': -73.25,
        'hermanos_sin_nombre': 1, 'amigos_sin_nombre': 0, 'ninos': 0}, const []),
      throwsA(isA<SinPermiso>()),
    );
```

- tiempo real:

```dart
    await lider.guardarCulto({'zona_id': zona, 'fecha': DateTime.now().toIso8601String().substring(0, 10), 'direccion': '$marca en vivo',
      'lat': 10.4625, 'lon': -73.2585, 'hermanos_sin_nombre': 4, 'amigos_sin_nombre': 1, 'ninos': 0}, const []);
```

Si queda sin uso el import de `supabase_flutter`, dejarlo: la prueba de tiempo real usa `PostgresChangeEvent`.

- [ ] **Step 8: Verificar**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!` y PASS. La integración se salta sin `IPUC_*`.

- [ ] **Step 9: Commit**

```bash
git add movil/lib/datos/reglas.dart movil/lib/datos/repositorio.dart movil/lib/pantallas/formulario_culto.dart movil/test/reglas_test.dart movil/test/integracion_test.dart
git commit -m "feat(app): culto con dueño, asistentes con nombre, sugerencias y corrección

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 11: App: corregir hogar, amigo y jornada, y botón Corregir

**Files:**
- Modify: `movil/lib/datos/repositorio.dart` (`guardarHogar`, `guardarReporte`, `corregirPersona` con `_conPermiso`)
- Modify: `movil/lib/pantallas/formulario_hogar.dart`, `formulario_persona.dart`, `formulario_reporte.dart`
- Modify: `movil/lib/pantallas/detalle.dart` (botón Corregir)

**Interfaces:**
- Consumes: `SinPermiso`, `_conPermiso` (Task 10); `PantallaDetalle` (Task 7); `FormularioCulto(registro:)` (Task 10).
- Produces:
  - `Future<String> guardarHogar(Map hogar, List integrantes)`, que lanza `SinPermiso`;
  - `Future<String> guardarReporte(Map reporte, List<String> manzanas, List<Map<String,String>> casos, {String? id})`;
  - `Future<void> corregirPersona(String id, Map<String, dynamic> fila)`;
  - `FormularioHogar/FormularioPersona/FormularioReporte({required sesion, Map<String, dynamic>? registro})`.

- [ ] **Step 1: Repositorio**

```dart
  Future<String> guardarHogar(Map<String, dynamic> hogar, List<Map<String, dynamic>> integrantes) =>
      _conPermiso(() async => await db.rpc('guardar_hogar', params: {'p_hogar': hogar, 'p_integrantes': integrantes}) as String);

  /// Con [id] corrige la jornada; sin él, la crea.
  Future<String> guardarReporte(Map<String, dynamic> reporte, List<String> manzanas, List<Map<String, String>> casos, {String? id}) =>
      _conPermiso(() async =>
          await db.rpc('guardar_reporte', params: {'p_id': id, 'p_reporte': reporte, 'p_manzanas': manzanas, 'p_casos': casos}) as String);

  /// Corrige la ficha de un amigo. RLS no da error si no deja cambiar la fila: devuelve cero filas.
  Future<void> corregirPersona(String id, Map<String, dynamic> fila) => _conPermiso(() async {
        final r = await db.from('personas').update(fila).eq('id', id).select('id');
        if (r.isEmpty) throw const SinPermiso();
      });
```

Conservar los comentarios `///` que ya tienen `guardarHogar` y `guardarReporte`.

- [ ] **Step 2: `FormularioHogar` corrige**

- Constructor: `const FormularioHogar({super.key, required this.sesion, this.registro});` y `final Map<String, dynamic>? registro;`.
- En el estado agregar `bool get _corrigiendo => widget.registro != null;` y:

```dart
  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    if (r == null) return;
    String t(Object? v) => (v as String?) ?? '';
    for (final k in ['familia', 'direccion', 'telefono', 'atendio', 'calamidad', 'peticion', 'notas']) {
      _c[k]!.text = t(r[k]);
    }
    _zona = r['zona_id'] as String;
    if (r['lat'] != null) _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
    _precision = (r['precision_m'] as num?)?.round();
    _oracion = r['pide_oracion'] == true;
    _autorizacion = r['autorizacion_menores'] == true;
    _estado = r['estado_seguimiento'] as String;
    _integrantes.clear();
    _textos.clear();
    for (final p in (r['personas'] as List? ?? const [])) {
      _integrantes.add(Integrante(
        id: p['id'] as String, nombre: t(p['nombre']), edad: p['edad'] == null ? '' : '${p['edad']}', parentesco: p['parentesco'] as String?,
        telefono: t(p['telefono']), peticion: t(p['peticion']), enfermo: p['enfermo'] == true, pideOracion: p['pide_oracion'] == true,
        entregoVida: p['entrego_vida'] == true, estado: (p['estado_seguimiento'] as String?) ?? 'nuevo',
        colegio: t(p['colegio']), grado: t(p['grado']), salud: t(p['salud']), talla: t(p['talla']), escuelaDominical: p['escuela_dominical'] == true,
      ));
      final c = _controles();
      for (final k in c.keys) {
        c[k]!.text = switch (k) { 'edad' => p['edad'] == null ? '' : '${p['edad']}', _ => t(p[k]) };
      }
      _textos.add(c);
    }
    if (_integrantes.isEmpty) { _integrantes.add(Integrante()); _textos.add(_controles()); }
  }
```

Si el estado ya tenía un `dispose` de Task 9, el `initState` va antes de él.

- `_guardar`: el mapa del hogar empieza con `if (_corrigiendo) 'id': widget.registro!['id'],`. Después de `catch` se agrega `on SinPermiso`:

```dart
    } on SinPermiso {
      if (mounted) avisar(context, 'No tiene permiso para corregir este registro.', error: true);
    } catch (_) {
```

- El aviso de éxito: `avisar(context, _corrigiendo ? 'Corrección guardada.' : 'Hogar guardado con ${_integrantes.length} integrantes.');` y `Navigator.of(context).pop(true);`.
- `FormularioPorPasos`: `titulo: _corrigiendo ? 'Corregir hogar' : 'BIS: hogar visitado'`, `textoGuardar: _corrigiendo ? 'Guardar corrección' : 'Guardar hogar'`.
- Agregar `import '../datos/repositorio.dart';` para `SinPermiso`.

- [ ] **Step 3: `FormularioPersona` corrige**

- Constructor con `this.registro` y `final Map<String, dynamic>? registro;`. Getter `_corrigiendo`.
- `initState`:

```dart
  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    if (r == null) return;
    for (final k in ['nombre', 'telefono', 'familia', 'direccion', 'calamidad', 'peticion', 'notas']) {
      _c[k]!.text = (r[k] as String?) ?? '';
    }
    _c['edad']!.text = r['edad'] == null ? '' : '${r['edad']}';
    _zona = r['zona_id'] as String;
    if (r['lat'] != null) _ubicacion = LatLng((r['lat'] as num).toDouble(), (r['lon'] as num).toDouble());
    _enfermo = r['enfermo'] == true;
    _oracion = r['pide_oracion'] == true;
    _entrego = r['entrego_vida'] == true;
    _estado = r['estado_seguimiento'] as String;
  }
```

- `_guardar`: armar la fila una vez y elegir el método:

```dart
      final fila = {
        'zona_id': _zona, 'nombre': _t('nombre'),
        'edad': _t('edad').isEmpty ? null : int.parse(_t('edad')), 'telefono': o('telefono'), 'direccion': o('direccion'),
        'lat': _ubicacion?.latitude, 'lon': _ubicacion?.longitude, 'familia': o('familia'),
        'calamidad': o('calamidad'), 'enfermo': _enfermo, 'pide_oracion': _oracion, 'peticion': _oracion ? o('peticion') : null,
        'entrego_vida': _entrego, 'estado_seguimiento': _estado, 'notas': o('notas'),
      };
      if (_corrigiendo) {
        await widget.sesion.repo.corregirPersona(widget.registro!['id'] as String, fila);
      } else {
        await widget.sesion.repo.guardarPersona({'tipo': 'amigo', ...fila});
      }
```

- El mismo `on SinPermiso`, aviso de éxito `_corrigiendo ? 'Corrección guardada.' : 'Ficha del amigo guardada.'`, y `pop(true)`.
- Título: `_corrigiendo ? 'Corregir amigo' : 'Amigo'`; botón: `_corrigiendo ? 'Guardar corrección' : 'Guardar amigo'`.
- Agregar `import '../datos/repositorio.dart';`.

- [ ] **Step 4: `FormularioReporte` corrige**

- Constructor con `this.registro` y el getter `_corrigiendo`.
- `initState`:

```dart
  @override
  void initState() {
    super.initState();
    final r = widget.registro;
    if (r == null) return;
    String t(Object? v) => v == null ? '' : '$v';
    _c['responsable']!.text = t(r['responsable_nombre']);
    _c['coordinador']!.text = t(r['coordinador_nombre']);
    _c['direccion']!.text = t(r['direccion']);
    _c['hogares']!.text = t(r['hogares_visitados']);
    _c['personas']!.text = t(r['personas_contactadas']);
    _c['aceptan']!.text = t(r['personas_aceptan_visita']);
    _c['nombres']!.text = t(r['nombres_visita']);
    _c['resultado']!.text = t(r['resultado_espiritual']);
    _c['ninos']!.text = r['ninos_alcanzados'] == null ? '0' : t(r['ninos_alcanzados']);
    _c['dificultad_otra']!.text = t(r['dificultad_otra']);
    _c['sugerencias']!.text = t(r['sugerencias']);
    _zona = r['zona_id'] as String;
    _fecha = r['fecha_jornada'] as String;
    _manzanas.addAll([for (final m in (r['reporte_manzanas'] as List? ?? const [])) m['manzana_id'] as String]);
    final casos = (r['casos_especiales'] as List? ?? const []).cast<Map<String, dynamic>>();
    final tipos = {for (final c in casos) c['tipo']};
    _enfermo = tipos.contains('enfermo');
    _sordo = tipos.contains('sordo');
    _consejeria = tipos.contains('consejeria');
    if (casos.isNotEmpty) _c['caso']!.text = t(casos.first['descripcion']);
    _evangelismoNinos = r['evangelismo_ninos'] == true;
    _receptividad = r['receptividad'] == null ? null : '${r['receptividad']}';
    _dificultad = r['dificultad'] as String?;
  }
```

- `_guardar`: `await widget.sesion.repo.guardarReporte({...}, _manzanas.toList(), [...], id: widget.registro?['id'] as String?);`, el mismo `on SinPermiso`, aviso `_corrigiendo ? 'Corrección guardada.' : 'Reporte guardado. Las manzanas ya están en verde.'` y `pop(true)`.
- La zona no cambia al corregir, porque `guardar_reporte` no la actualiza: en el `SelectorZona` poner `puedeElegir: s.eligeZona && !_corrigiendo`.
- Título: `_corrigiendo ? 'Corregir jornada' : 'Jornada de evangelismo'`; botón: `_corrigiendo ? 'Guardar corrección' : 'Guardar reporte'`.
- Agregar `import '../datos/repositorio.dart';`.

- [ ] **Step 5: Botón Corregir en el detalle**

En `pantallas/detalle.dart`, agregar imports de los cuatro formularios y reemplazar `_encabezado`:

```dart
  Future<void> _corregir(Fila r) async {
    final s = widget.sesion;
    final Widget formulario = switch (widget.seccion) {
      SeccionRegistro.cultos => FormularioCulto(sesion: s, registro: r),
      SeccionRegistro.bis => FormularioHogar(sesion: s, registro: r),
      SeccionRegistro.amigos => FormularioPersona(sesion: s, registro: r),
      SeccionRegistro.evangelismo => FormularioReporte(sesion: s, registro: r),
    };
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => formulario));
    if (mounted) _cargar();
  }

  List<Widget> _encabezado(Fila r) => [
        if (r['creado_por'] == widget.sesion.perfil.id) Padding(padding: const EdgeInsets.only(bottom: 10), child: Aviso('Registrado por usted')),
        if (r['editable'] == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FilledButton.icon(onPressed: () => _corregir(r), icon: const Icon(Icons.edit), label: const Text('Corregir')),
          ),
      ];
```

Imports: `import 'formulario_culto.dart'; import 'formulario_hogar.dart'; import 'formulario_persona.dart'; import 'formulario_reporte.dart';`.

- [ ] **Step 6: Verificar**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!` y PASS.

- [ ] **Step 7: Probar a mano**

Run: `cd movil && flutter run`.
Expected, con una cuenta de líder:
- en Registros, abrir un registro propio de cada sección, tocar «Corregir», cambiar un dato, guardar;
- el detalle y la tabla muestran el cambio;
- en un registro de otro líder no aparece «Corregir».

- [ ] **Step 8: Commit**

```bash
git add movil/lib/datos/repositorio.dart movil/lib/pantallas/formulario_hogar.dart movil/lib/pantallas/formulario_persona.dart movil/lib/pantallas/formulario_reporte.dart movil/lib/pantallas/detalle.dart
git commit -m "feat(app): corregir hogares, amigos y jornadas desde el detalle

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 12: Pruebas de integración de la app

**Files:**
- Modify: `movil/test/integracion_test.dart`

**Interfaces:**
- Consumes: `Repositorio.guardarCulto`, `registros`, `registro`, `guardarPersona`, `corregirPersona`, `SinPermiso`; `configDe`, `SeccionRegistro`; `Asistente`.

- [ ] **Step 1: Agregar los casos**

Agregar los imports `package:evangelismo_ipuc/datos/registros.dart` y `package:evangelismo_ipuc/datos/reglas.dart`. Dentro de `main()`, al final:

```dart
  test('culto con asistentes: se guarda, se lee en Registros con editable y se corrige; otra zona no lo ve', () async {
    final hoy = DateTime.now().toIso8601String().substring(0, 10);
    final lider = nuevo();
    await lider.ingresar(env['IPUC_LIDER']!, env['IPUC_LIDER_CLAVE']!);
    final zona = (await lider.perfil())!.zonaId!;
    final culto = {
      'zona_id': zona, 'fecha': hoy, 'direccion': '$marca asistentes', 'dueno_casa': 'Hna. Rosa', 'lat': 10.4625, 'lon': -73.2585,
      'hermanos_sin_nombre': 2, 'amigos_sin_nombre': 0, 'ninos': 1, 'ofrenda': 10000,
    };
    final id = await lider.guardarCulto(culto, [
      Asistente('hermano', '$marca Pedro').aFila(),
      Asistente('amigo', '$marca Ana', telefono: '3001234567').aFila(),
    ]);

    final filas = await lider.registros(configDe(SeccionRegistro.cultos), desde: hoy, hasta: hoy);
    final fila = filas.firstWhere((f) => f['id'] == id);
    expect(fila['editable'], isTrue);
    expect([fila['hermanos'], fila['amigos'], fila['dueno_casa']], [3, 1, 'Hna. Rosa']);

    final detalle = (await lider.registro(SeccionRegistro.cultos, id))!;
    expect((detalle['culto_asistentes'] as List).map((a) => a['telefono']), containsAll([null, '3001234567']));

    await lider.guardarCulto({...culto, 'id': id, 'hermanos_sin_nombre': 0}, [Asistente('hermano', '$marca Pedro').aFila()]);
    final corregido = (await lider.registro(SeccionRegistro.cultos, id))!;
    expect([corregido['hermanos'], corregido['amigos']], [1, 0]);

    final ajeno = nuevo();
    await ajeno.ingresar(env['IPUC_AJENO']!, env['IPUC_AJENO_CLAVE']!);
    expect(await ajeno.registro(SeccionRegistro.cultos, id), isNull);
    await expectLater(ajeno.guardarCulto({...culto, 'id': id}, const []), throwsA(isA<SinPermiso>()));
    await Future.wait([lider.salir(), ajeno.salir()]);
  }, skip: sinDatos, timeout: const Timeout(Duration(minutes: 2)));

  test('el coordinador corrige la ficha de un amigo; otra zona no puede', () async {
    final lider = nuevo();
    await lider.ingresar(env['IPUC_LIDER']!, env['IPUC_LIDER_CLAVE']!);
    final zona = (await lider.perfil())!.zonaId!;
    final id = await lider.guardarPersona({'tipo': 'amigo', 'zona_id': zona, 'nombre': '$marca amigo'});

    final coordinador = nuevo();
    await coordinador.ingresar(env['IPUC_COORDINADOR']!, env['IPUC_COORDINADOR_CLAVE']!);
    final filas = await coordinador.registros(configDe(SeccionRegistro.amigos));
    expect(filas.firstWhere((f) => f['id'] == id)['editable'], isTrue);
    await coordinador.corregirPersona(id, {'nombre': '$marca amigo corregido'});
    expect((await lider.registro(SeccionRegistro.amigos, id))!['nombre'], '$marca amigo corregido');

    final ajeno = nuevo();
    await ajeno.ingresar(env['IPUC_AJENO']!, env['IPUC_AJENO_CLAVE']!);
    await expectLater(ajeno.corregirPersona(id, {'nombre': '$marca intruso'}), throwsA(isA<SinPermiso>()));
    await Future.wait([lider.salir(), coordinador.salir(), ajeno.salir()]);
  }, skip: sinDatos, timeout: const Timeout(Duration(minutes: 2)));
```

`scripts/probar-movil.mjs` ya borra los cultos por `direccion like marca%`, con sus asistentes en cascada, y las personas por `nombre like marca%`. No necesita cambios.

- [ ] **Step 2: Correr las pruebas sin internet**

Run: `cd movil && flutter analyze && flutter test`
Expected: `No issues found!`. Las pruebas de integración se saltan.

- [ ] **Step 3: Correr la integración contra Supabase**

Este paso crea y borra cuentas temporales en el proyecto real, como ya se hacía; requiere que la migración de Task 1 esté aplicada.

Run: `node scripts/probar-movil.mjs`
Expected: todas las pruebas pasan, y la línea `Cuentas restantes:` muestra el mismo número que había antes de correrlas.

- [ ] **Step 4: Commit**

```bash
git add movil/test/integracion_test.dart
git commit -m "test(app): integración de asistentes, editable y corrección

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 13: Versión, README y puesta en marcha

**Files:**
- Modify: `movil/pubspec.yaml` (`version: 1.0.2+3` → `version: 1.1.0+4`)
- Modify: `movil/README.md` (sección «Qué hace» y lista de pruebas)

- [ ] **Step 1: Subir la versión**

En `movil/pubspec.yaml`, cambiar `version: 1.0.2+3` por `version: 1.1.0+4`.

- [ ] **Step 2: Actualizar el README**

En «Qué hace», reemplazar la viñeta del culto y agregar Registros:

```markdown
- **Culto en casa:** ubicación con el GPS o escribiendo la dirección, que se dibuja sola en el mapa; dueño de la casa; hermanos y amigos con nombre (con teléfono opcional para los amigos) más los contados sin nombre; niños, ofrenda y enfermos. La app sugiere nombres ya usados en la zona.
- **Registros:** lo que ya se cargó, por sección (cultos, BIS, amigos y evangelismo), en tablas que se ordenan tocando el encabezado, con buscador, período, zona y una fila de totales. Tocar una fila abre el detalle. Si la base de datos lo permite (✎), se puede corregir con el mismo formulario. Eliminar sigue siendo solo del administrador en la web.
```

En «Pruebas», el comando sin internet pasa a:

```
flutter test test/reglas_test.dart test/registros_test.dart test/tabla_test.dart test/ingreso_test.dart
```

- [ ] **Step 3: Verificación completa**

Run: `npx tsc --noEmit && npm test && npx eslint src && cd movil && flutter analyze && flutter test`
Expected: todo PASS. ESLint sin errores nuevos.

- [ ] **Step 4: Commit**

```bash
git add movil/pubspec.yaml movil/README.md
git commit -m "chore(app): versión 1.1.0 con Registros y asistentes de cultos

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 5: Puesta en marcha (cada paso con confirmación del usuario)**

Orden del spec §7:

1. La migración ya se aplicó en Task 1.
2. Publicar la web enseguida. Preguntar al usuario: «¿Subo la rama feat/registros-app-movil y la uno a main para que se publique la web?». Hasta que se publique, una corrección de culto desde la web antigua cambia los totales sin tocar los contadores sin nombre.
3. Compilar la APK. Preguntar al usuario: «¿Compilo la APK 1.1.0 con node scripts/compilar-apk.mjs?». El archivo queda en el Escritorio como `Evangelismo-IPUC-1.1.0.apk`, y el usuario la reparte.

---

## Self-review

**Cobertura del spec:**

| Spec | Dónde se cumple |
|---|---|
| §1.1 `editable` | Task 1 |
| §1.2 política de integrantes | Task 1 |
| §1.3 columnas, relleno, trigger de la APK anterior, `culto_asistentes` y su RLS | Task 1 |
| §1.4 `guardar_culto` | Task 1, que además acepta `p_asistentes null` para la web de §5 |
| §1.5 visitas del amigo y orden de `guardar_hogar` | Task 1 |
| §2.1 navegación | Task 8 |
| §2.2 filtros | Task 5 (rangos y búsqueda) y Task 8 (interfaz) |
| §2.3 tabla | Task 5 (columnas y totales) y Task 6 (widget) |
| §2.3 estados de carga, vacío y error | Task 6 y Task 8 |
| §2.4 recarga, tiempo real con 1 s y lotes de 1000 | Task 8 |
| §2.5 piezas | Tasks 5 a 8 |
| §3.1 formulario del culto | Task 10 |
| §3.2 sugerencias | Task 10 |
| §3.3 dirección automática | Task 9 |
| §4.1 detalle | Task 7 |
| §4.2 corregir | Task 10 (culto) y Task 11 (los demás y el botón) |
| §5 web | Tasks 2, 3 y 4 |
| §6 pruebas | Task 1 (seguridad); Tasks 5, 6, 9 y 10 (app sin internet); Task 2 (`roles.test`); Task 12 (integración) |
| §7 puesta en marcha | Task 1 (migración) y Task 13 |

**Tipos y nombres:** el enum es `SeccionRegistro` en todo el plan, porque `campos.dart` ya tiene un widget `Seccion`. Los nombres que usan las tareas posteriores coinciden con los bloques *Interfaces*: `configDe`, `Fila`, `Columna`, `TablaRegistros`, `FalloCarga`, `colorSeccion`, `SinPermiso`, `registros`, `registro`, `nombresConocidos`, `corregirPersona` y `guardarReporte(id:)`.
