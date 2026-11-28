-- Una sola casa, no una fila de casas.
-- Las figuras de Microsoft a veces juntan varias casas pegadas en una sola. Se prefiere la casa de
-- OpenStreetMap (dibujadas una por una) y, si solo hay una figura grande, se recorta un lote de unos
-- 8 m de frente por 18 m de fondo en el punto marcado, entrando desde la fachada más cercana.

create or replace function casa_en(p_lat double precision, p_lon double precision) returns jsonb
language plpgsql stable set search_path = public, extensions as $$
declare
  p geometry := st_setsrid(st_makepoint(p_lon, p_lat), 4326);
  e record;
  g geometry; pm geometry; env geometry; a geometry; b geometry; c geometry;
  ux float8; uy float8; vx float8; vy float8; l float8;
  frente geometry; tira geometry; pedazo geometry;
  FRENTE_M constant float8 := 8;   -- ancho de un lote típico
  FONDO_M constant float8 := 18;   -- fondo de una casa típica
  MAX_CASA_M2 constant float8 := 220;
  utm constant int := 32618;       -- UTM 18N: metros reales en Valledupar
begin
  -- 1. Casa de OSM que contiene el punto: ya es una sola casa.
  select geom, fuente into e from edificios where fuente = 'osm' and st_contains(geom, p) limit 1;
  -- 2. Si no, la figura más cercana a menos de 12 m (prefiriendo OSM a igual distancia).
  if not found then
    select geom, fuente into e from edificios
    where st_dwithin(geom::geography, p::geography, 12)
    order by st_distance(geom::geography, p::geography), (fuente = 'osm') desc
    limit 1;
  end if;
  if not found then
    return jsonb_build_object('geometria', st_asgeojson(st_envelope(st_buffer(p::geography, 5)::geometry), 7)::jsonb, 'fuente', 'estimada');
  end if;

  g := st_transform(e.geom, utm);
  if st_area(g) <= MAX_CASA_M2 then
    return jsonb_build_object('geometria', st_asgeojson(e.geom, 7)::jsonb, 'fuente', e.fuente);
  end if;

  -- Figura grande: varias casas pegadas. El lado largo del rectángulo que la envuelve va a lo largo de la calle.
  pm := st_transform(p, utm);
  env := st_orientedenvelope(g);
  a := st_pointn(st_exteriorring(env), 1);
  b := st_pointn(st_exteriorring(env), 2);
  c := st_pointn(st_exteriorring(env), 3);
  if st_distance(a, b) >= st_distance(b, c) then
    ux := st_x(b) - st_x(a); uy := st_y(b) - st_y(a);
  else
    ux := st_x(c) - st_x(b); uy := st_y(c) - st_y(b);
  end if;
  l := sqrt(ux * ux + uy * uy);
  ux := ux / l; uy := uy / l;
  vx := -uy; vy := ux;

  -- La fachada más cercana al punto, y hacia dónde queda el interior.
  frente := st_closestpoint(st_exteriorring(g), pm);
  if not st_contains(g, st_translate(frente, vx * 3, vy * 3)) then vx := -vx; vy := -vy; end if;

  -- Lote de FRENTE_M de ancho a lo largo de la calle y FONDO_M hacia adentro.
  tira := st_setsrid(st_makepolygon(st_makeline(array[
    st_translate(frente, -ux * FRENTE_M / 2 - vx, -uy * FRENTE_M / 2 - vy),
    st_translate(frente,  ux * FRENTE_M / 2 - vx,  uy * FRENTE_M / 2 - vy),
    st_translate(frente,  ux * FRENTE_M / 2 + vx * FONDO_M,  uy * FRENTE_M / 2 + vy * FONDO_M),
    st_translate(frente, -ux * FRENTE_M / 2 + vx * FONDO_M, -uy * FRENTE_M / 2 + vy * FONDO_M),
    st_translate(frente, -ux * FRENTE_M / 2 - vx, -uy * FRENTE_M / 2 - vy)
  ])), utm);
  select d.geom into pedazo
  from st_dump(st_collectionextract(st_intersection(g, tira), 3)) d
  order by st_distance(d.geom, frente)
  limit 1;

  if pedazo is null or st_area(pedazo) < 20 then
    return jsonb_build_object('geometria', st_asgeojson(st_envelope(st_buffer(p::geography, 5)::geometry), 7)::jsonb, 'fuente', 'estimada');
  end if;
  return jsonb_build_object('geometria', st_asgeojson(st_transform(pedazo, 4326), 7)::jsonb, 'fuente', 'recortada');
end $$;

revoke execute on function casa_en(double precision, double precision) from public, anon;
grant execute on function casa_en(double precision, double precision) to authenticated;
