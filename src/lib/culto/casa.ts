import { sinTildes } from "@/lib/texto";

/** La dirección cambió después de elegir una casa reciente y el punto sigue siendo el de esa casa. */
export const avisoCasa = (casa: { direccion: string } | null, direccion: string) =>
  casa && sinTildes(casa.direccion) !== sinTildes(direccion) ? `El punto es de ${casa.direccion}. Verifique que sea la casa.` : "";

/** El dueño al elegir una casa. [puesto] es el que dejó la casa anterior: ese sí se quita si la nueva no tiene. */
export const duenoAlElegir = (deLaCasa: string, escrito: string, puesto: string) => deLaCasa || (escrito === puesto ? "" : escrito);
