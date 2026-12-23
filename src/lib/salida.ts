// Las listas de textos (las manzanas) no tienen orden: quitar una y volverla a marcar no es un cambio.
const comparable = (datos: unknown) =>
  JSON.stringify(datos, (_, v) => (Array.isArray(v) && v.every((x) => typeof x === "string") ? [...v].sort() : v));

/** Si el formulario es distinto de como se abrió (o de como quedó tras «registrar otro»). */
export const hayCambios = <T>(base: T, datos: T) => comparable(base) !== comparable(datos);

/** Si un enlace deja la página: otra ruta o consulta de este sitio. Las de fuera las pregunta el navegador al descargar. */
export function saleDeAqui(destino: string, aqui: string) {
  const a = new URL(destino, aqui), b = new URL(aqui);
  return a.origin === b.origin && (a.pathname !== b.pathname || a.search !== b.search);
}
