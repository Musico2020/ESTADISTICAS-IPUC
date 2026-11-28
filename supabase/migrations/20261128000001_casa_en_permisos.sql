-- casa_en solo para usuarios con sesión: las funciones nuevas heredan permiso de ejecución para public.
revoke execute on function casa_en(double precision, double precision) from public, anon;
grant execute on function casa_en(double precision, double precision) to authenticated;
