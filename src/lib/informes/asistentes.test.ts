import { describe, expect, it } from "vitest";
import { ENCABEZADOS_ASISTENTES, filasAsistentes, type AsistenteInforme } from "./asistentes";

const culto = (fecha: string) => ({ fecha, direccion: "Calle 1", dueno_casa: "Hna. Rosa", zona_id: "z1", zonas: { nombre: "Zona 1" } });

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
});
