-- Casas detectadas por satélite, ficha de los niños de BIS e importación con manzanas.

create extension if not exists postgis with schema extensions;

-- Contornos de casas: Microsoft Global ML Building Footprints (satélite) y OpenStreetMap.
create table edificios (
  id bigint generated always as identity primary key,
  geom extensions.geometry(Polygon, 4326) not null,
  fuente text not null check (fuente in ('microsoft', 'osm'))
);
create index on edificios using gist (geom);
alter table edificios enable row level security;
create policy edificios_leer on edificios for select to authenticated using (true);

-- La casa en un punto: la que lo contiene; si no, la más cercana a menos de 12 m;
-- si no hay ninguna dibujada, un lote estimado de unos 10 m alrededor del punto.
create function casa_en(p_lat double precision, p_lon double precision) returns jsonb
language sql stable set search_path = public, extensions as $$
  with p as (select st_setsrid(st_makepoint(p_lon, p_lat), 4326) g),
  encontrada as (
    (select e.geom, e.fuente, 0::float8 d from edificios e, p where st_contains(e.geom, p.g) limit 1)
    union all
    (select e.geom, e.fuente, st_distance(e.geom::geography, p.g::geography) d from edificios e, p
      where st_dwithin(e.geom::geography, p.g::geography, 12)
      order by e.geom <-> p.g limit 1)
    limit 1
  )
  select coalesce(
    (select jsonb_build_object('geometria', st_asgeojson(geom, 7)::jsonb, 'fuente', fuente) from encontrada),
    (select jsonb_build_object('geometria', st_asgeojson(st_envelope(st_buffer(p.g::geography, 5)::geometry), 7)::jsonb, 'fuente', 'estimada') from p)
  )
$$;
grant execute on function casa_en(double precision, double precision) to authenticated;
revoke execute on function casa_en(double precision, double precision) from anon;

-- Cada registro con ubicación guarda el contorno de su casa para dibujarlo en el mapa.
alter table cultos add column casa jsonb;
alter table hogares add column casa jsonb;
alter table personas add column casa jsonb;

create function poner_casa() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.lat is null or new.lon is null then
    new.casa := null;
  elsif tg_op = 'INSERT' or new.lat is distinct from old.lat or new.lon is distinct from old.lon or new.casa is null then
    new.casa := casa_en(new.lat, new.lon) -> 'geometria';
  end if;
  return new;
end $$;
create trigger cultos_casa before insert or update on cultos for each row execute function poner_casa();
create trigger hogares_casa before insert or update on hogares for each row execute function poner_casa();
create trigger personas_casa before insert or update on personas for each row execute function poner_casa();

-- Ficha propia de los niños (integrantes menores de 18) de BIS.
alter table personas
  add column colegio text,
  add column grado text,
  add column salud text,
  add column talla text,
  add column escuela_dominical boolean not null default false;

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
    update hogares set zona_id = (p_hogar->>'zona_id')::uuid, familia = p_hogar->>'familia', direccion = p_hogar->>'direccion',
      lat = (p_hogar->>'lat')::float8, lon = (p_hogar->>'lon')::float8, precision_m = (p_hogar->>'precision_m')::float8,
      telefono = p_hogar->>'telefono', calamidad = p_hogar->>'calamidad', pide_oracion = coalesce((p_hogar->>'pide_oracion')::bool, false),
      peticion = p_hogar->>'peticion', atendio = p_hogar->>'atendio', autorizacion_menores = coalesce((p_hogar->>'autorizacion_menores')::bool, false),
      estado_seguimiento = coalesce(p_hogar->>'estado_seguimiento', 'nuevo'), notas = p_hogar->>'notas'
    where id = v_id;
    if not found then raise exception 'No puede corregir este hogar' using errcode = '42501'; end if;
  end if;

  select coalesce(array_agg((x->>'id')::uuid), '{}') into v_conservar
  from jsonb_array_elements(p_integrantes) x where nullif(x->>'id', '') is not null;
  delete from personas where hogar_id = v_id and id <> all (v_conservar);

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

-- Importación: si la fila trae las manzanas ubicadas por la dirección, se marcan y el reporte no queda pendiente.
create or replace function importar_reportes(p_filas jsonb) returns int
language plpgsql set search_path = public as $$
declare e jsonb; v_id uuid; v_n int := 0; v_manzanas uuid[];
begin
  if not es_admin() then raise exception 'Sin acceso' using errcode = '42501'; end if;
  for e in select * from jsonb_array_elements(p_filas) loop
    select coalesce(array_agg(m::uuid), '{}') into v_manzanas from jsonb_array_elements_text(coalesce(e -> 'manzanas', '[]')) m;
    insert into reportes (zona_id, responsable_nombre, coordinador_nombre, fecha_jornada, direccion,
      hogares_visitados, personas_contactadas, personas_aceptan_visita, nombres_visita, resultado_espiritual,
      evangelismo_ninos, ninos_alcanzados, receptividad, dificultad, dificultad_otra, sugerencias,
      origen, huella_importacion, manzanas_pendientes)
    select zona_id, responsable_nombre, coordinador_nombre, fecha_jornada, direccion,
      hogares_visitados, personas_contactadas, personas_aceptan_visita, nombres_visita, resultado_espiritual,
      evangelismo_ninos, ninos_alcanzados, receptividad, dificultad, dificultad_otra, sugerencias,
      'google_forms', huella_importacion, cardinality(v_manzanas) = 0
    from jsonb_populate_record(null::reportes, e -> 'reporte')
    on conflict (huella_importacion) do nothing
    returning id into v_id;
    if v_id is not null then
      v_n := v_n + 1;
      insert into reporte_manzanas (reporte_id, manzana_id) select v_id, m from unnest(v_manzanas) m on conflict do nothing;
      insert into casos_especiales (reporte_id, zona_id, tipo, descripcion)
        select v_id, (e -> 'reporte' ->> 'zona_id')::uuid, c ->> 'tipo', c ->> 'descripcion'
        from jsonb_array_elements(e -> 'casos') c;
      v_id := null;
    end if;
  end loop;
  return v_n;
end $$;
