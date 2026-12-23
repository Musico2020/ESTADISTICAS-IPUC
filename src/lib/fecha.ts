/** La fecha de hoy en Colombia (UTC-5 todo el año). En UTC, después de las 7 p. m. ya sería mañana. */
export const hoyColombia = (ahora = new Date()) => new Date(ahora.getTime() - 5 * 3_600_000).toISOString().slice(0, 10);

/** El día en Colombia de un momento guardado con hora (creado_en). */
export const fechaColombia = (momento: string) => hoyColombia(new Date(momento));

/** Del comienzo de [desde] al final de [hasta] en Colombia, para filtrar por creado_en: un día sin hora se corta en UTC. */
export const limitesColombia = (desde: string, hasta: string) => [`${desde}T00:00:00-05:00`, `${hasta}T23:59:59.999999-05:00`] as const;

const DIAS = ["domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado"];
const MESES = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"];

/** «Hoy, martes 22 de diciembre» o «Miércoles 16 de diciembre». El año solo aparece si no es el actual. */
export function textoFecha(iso: string, hoy = hoyColombia()): string {
  if (!iso) return "Sin fecha";
  const [anio, mes, dia] = iso.split("-").map(Number);
  const texto = `${DIAS[new Date(Date.UTC(anio, mes - 1, dia)).getUTCDay()]} ${dia} de ${MESES[mes - 1]}`;
  if (iso === hoy) return `Hoy, ${texto}`;
  return texto[0].toUpperCase() + texto.slice(1) + (iso.slice(0, 4) === hoy.slice(0, 4) ? "" : ` de ${anio}`);
}
