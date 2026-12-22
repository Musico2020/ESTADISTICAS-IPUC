// Hoja «Asistentes de cultos» del informe. Solo sale si se piden los datos personales.
export type AsistenteInforme = {
  tipo: "hermano" | "amigo"; nombre: string; telefono: string | null;
  cultos: { fecha: string; direccion: string; dueno_casa: string | null; zona_id: string; zonas: { nombre: string } | null } | null;
};

export const ENCABEZADOS_ASISTENTES = ["Fecha", "Zona", "Dueño", "Dirección", "Tipo", "Nombre", "Teléfono"];

// Por fecha, zona y dirección antes del nombre: dos cultos del mismo día no se mezclan.
export function filasAsistentes(a: AsistenteInforme[]): (string | null)[][] {
  return [...a]
    .sort((x, y) => (x.cultos?.fecha ?? "").localeCompare(y.cultos?.fecha ?? "")
      || (x.cultos?.zonas?.nombre ?? "").localeCompare(y.cultos?.zonas?.nombre ?? "", "es", { numeric: true })
      || (x.cultos?.direccion ?? "").localeCompare(y.cultos?.direccion ?? "", "es")
      || x.nombre.localeCompare(y.nombre, "es"))
    .map((x) => [x.cultos?.fecha ?? "", x.cultos?.zonas?.nombre ?? "", x.cultos?.dueno_casa ?? "", x.cultos?.direccion ?? "",
      x.tipo === "hermano" ? "Hermano" : "Amigo", x.nombre, x.telefono]);
}
