import { describe, expect, it } from "vitest";
import { filtrarFilas, ordenarFilas } from "./tabla";

const filas = [{ n: "Zoila", v: 2 }, { n: "Álvaro", v: null }, { n: "beto", v: 10 }];
const nombres = (f: typeof filas) => f.map((x) => x.n);

describe("tablas", () => {
  it("ordena textos en español y no cambia la lista original", () => {
    expect(nombres(ordenarFilas(filas, (f) => f.n, false))).toEqual(["Álvaro", "beto", "Zoila"]);
    expect(nombres(filas)).toEqual(["Zoila", "Álvaro", "beto"]);
  });
  it("ordena números como números y deja lo vacío al final en los dos sentidos", () => {
    expect(nombres(ordenarFilas(filas, (f) => f.v, false))).toEqual(["Zoila", "beto", "Álvaro"]);
    expect(nombres(ordenarFilas(filas, (f) => f.v, true))).toEqual(["beto", "Zoila", "Álvaro"]);
  });
  it("busca todas las palabras sin fijarse en tildes ni mayúsculas", () => {
    const casas = [{ t: "Calle 18B # 19-30 Rosa Pérez" }, { t: "Carrera 21 Rosa Daza" }];
    expect(filtrarFilas(casas, "rosa perez", (f) => f.t)).toEqual([casas[0]]);
    expect(filtrarFilas(casas, "  ", (f) => f.t)).toEqual(casas);
  });
});
