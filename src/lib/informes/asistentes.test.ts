import { describe, expect, it } from "vitest";
import { ENCABEZADOS_ASISTENTES, filasAsistentes, type AsistenteInforme } from "./asistentes";

const culto = (fecha: string, zona = "Zona 1", direccion = "Calle 1") =>
  ({ fecha, direccion, dueno_casa: "Hna. Rosa", zona_id: "z1", zonas: { nombre: zona } });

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
  it("dos cultos del mismo día no se mezclan: zona y dirección van antes del nombre", () => {
    const a: AsistenteInforme[] = [
      { tipo: "hermano", nombre: "Ana", telefono: null, cultos: culto("2026-12-18", "Zona 10", "Calle 1") },
      { tipo: "hermano", nombre: "Beto", telefono: null, cultos: culto("2026-12-18", "Zona 2", "Calle 9") },
      { tipo: "hermano", nombre: "Carla", telefono: null, cultos: culto("2026-12-18", "Zona 2", "Calle 1") },
      { tipo: "hermano", nombre: "Abel", telefono: null, cultos: culto("2026-12-18", "Zona 2", "Calle 9") },
    ];
    expect(filasAsistentes(a).map((f) => [f[1], f[3], f[5]])).toEqual([
      ["Zona 2", "Calle 1", "Carla"],
      ["Zona 2", "Calle 9", "Abel"],
      ["Zona 2", "Calle 9", "Beto"],
      ["Zona 10", "Calle 1", "Ana"],
    ]);
  });
});
