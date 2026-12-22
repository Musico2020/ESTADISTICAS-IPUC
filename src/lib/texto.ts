// Lo que escriben los usuarios se muestra dentro de ventanas de Leaflet, que interpretan HTML.
export const escaparHtml = (t: string) =>
  t.replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!);

/** Para comparar y buscar: sin tildes, en minúsculas y con un solo espacio entre palabras. */
export const sinTildes = (t: string) => t.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().replace(/\s+/g, " ").trim();
