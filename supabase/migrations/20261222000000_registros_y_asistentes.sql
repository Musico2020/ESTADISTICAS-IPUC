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

-- La web anterior (pestañas abiertas) y un update directo cambian hermanos o amigos sin tocar los sin nombre:
-- se recalculan con los nombres guardados para que la próxima corrección no devuelva el total viejo.
-- guardar_culto se salta esto: fija los contadores él mismo y cambia la lista después de su update,
-- así que aquí contaría la lista vieja. Saltarlo solo deja de mantener un contador que el cliente ya puede escribir.
-- security definer solo para contar los nombres del mismo culto sin depender de lo que el usuario alcanza a leer.
create function cultos_sin_nombre_corregir() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(current_setting('ipuc.guardar_culto', true), '') = 'on' then return new; end if;
  if new.hermanos is distinct from old.hermanos and new.hermanos_sin_nombre is not distinct from old.hermanos_sin_nombre then
    new.hermanos_sin_nombre := greatest(new.hermanos - (select count(*) from culto_asistentes where culto_id = new.id and tipo = 'hermano'), 0);
  end if;
  if new.amigos is distinct from old.amigos and new.amigos_sin_nombre is not distinct from old.amigos_sin_nombre then
    new.amigos_sin_nombre := greatest(new.amigos - (select count(*) from culto_asistentes where culto_id = new.id and tipo = 'amigo'), 0);
  end if;
  return new;
end $$;
create trigger cultos_sin_nombre_corregir before update of hermanos, amigos on cultos
  for each row execute function cultos_sin_nombre_corregir();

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
--    Sin lista (null o el jsonb null) deja la lista guardada como está (la web corrige sin tocar los nombres).
--    security invoker: se aplican las mismas reglas que en un insert o update directo.
create function guardar_culto(p_culto jsonb, p_asistentes jsonb) returns uuid
language plpgsql security invoker set search_path = public as $$
declare
  v_id uuid := nullif(p_culto->>'id', '')::uuid;
  v_lista boolean := coalesce(jsonb_typeof(p_asistentes) = 'array', false);
  v_h int := 0; v_a int := 0;
  v_hs int := coalesce((p_culto->>'hermanos_sin_nombre')::int, 0);
  v_as int := coalesce((p_culto->>'amigos_sin_nombre')::int, 0);
begin
  if v_lista then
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
    -- Los contadores ya salen cuadrados de aquí; el trigger cultos_sin_nombre_corregir no debe recalcularlos
    -- con la lista vieja (la nueva se guarda después).
    perform set_config('ipuc.guardar_culto', 'on', true);
    update cultos set zona_id = (p_culto->>'zona_id')::uuid, fecha = (p_culto->>'fecha')::date, direccion = p_culto->>'direccion',
      dueno_casa = nullif(trim(p_culto->>'dueno_casa'), ''), lat = (p_culto->>'lat')::float8, lon = (p_culto->>'lon')::float8,
      precision_m = round((p_culto->>'precision_m')::numeric)::int, hermanos = v_h + v_hs, amigos = v_a + v_as,
      ninos = (p_culto->>'ninos')::int, hermanos_sin_nombre = v_hs, amigos_sin_nombre = v_as,
      ofrenda = coalesce((p_culto->>'ofrenda')::bigint, 0), hubo_enfermos = coalesce((p_culto->>'hubo_enfermos')::bool, false),
      se_oro_enfermos = coalesce((p_culto->>'se_oro_enfermos')::bool, false), observaciones = nullif(trim(p_culto->>'observaciones'), '')
    where id = v_id;
    if not found then raise exception 'No tiene permiso para corregir este culto' using errcode = '42501'; end if;
    perform set_config('ipuc.guardar_culto', '', true);
  end if;

  if v_lista then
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

-- 5c. Registros en la app escucha las jornadas en tiempo real, como ya pasa con cultos, personas y hogares.
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'reportes') then
    alter publication supabase_realtime add table reportes;
  end if;
end $$;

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
