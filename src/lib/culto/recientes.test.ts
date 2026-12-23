import { describe, expect, it } from "vitest";
import { casasRecientes } from "./recientes";

const f = (direccion: string, dueno_casa: string | null = null, lat = 10) => ({ direccion, dueno_casa, lat, lon: -73 });

describe("casasRecientes", () => {
  it("deja la visita más reciente de cada casa, sin fijarse en mayúsculas, tildes ni espacios", () => {
    const r = casasRecientes([f("Calle 18B # 19-30", "Rosa Pérez", 1), f("Carrera 21 # 17-08"), f("calle 18b  # 19-30", "Otra", 2)]);
    expect(r).toEqual([
      { direccion: "Calle 18B # 19-30", dueno_casa: "Rosa Pérez", lat: 1, lon: -73 },
      { direccion: "Carrera 21 # 17-08", dueno_casa: "", lat: 10, lon: -73 },
    ]);
  });
  it("cuenta una sola vez la misma dirección escrita con y sin tildes", () => {
    const r = casasRecientes([f("Callejón Pérez # 4-5"), f("Callejon Perez # 4-5")]);
    expect(r.map((c) => c.direccion)).toEqual(["Callejón Pérez # 4-5"]);
  });
  it("respeta el tope", () => {
    expect(casasRecientes(Array.from({ length: 20 }, (_, n) => f(`Calle ${n}`)))).toHaveLength(8);
  });
});
