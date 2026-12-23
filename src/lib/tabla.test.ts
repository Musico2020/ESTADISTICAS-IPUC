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

describe("buscar un teléfono", () => {
  const formas = ["300 123 4567", "3001234567", "300-123-4567", "+57 300 123 4567"];
  const mismo = formas.map((tel) => ({ n: "Ana", tel }));
  const luis = { n: "Luis", tel: "315 555 0012" };
  const amigos = [...mismo, luis, { n: "Marta", tel: null }];
  const texto = (f: (typeof amigos)[number]) => `${f.n} ${f.tel ?? ""}`;
  const buscar = (consulta: string) => filtrarFilas(amigos, consulta, texto, (f) => f.tel);

  it("lo encuentra escrito de cualquier forma", () => {
    for (const consulta of formas) expect(buscar(consulta)).toEqual(mismo);
  });
  it("basta una parte de 4 cifras o más, aunque quede entre dos grupos", () => {
    expect(buscar("3-4567")).toEqual(mismo);
    expect(buscar("5500")).toEqual([luis]);
    expect(buscar("01-2")).toEqual([]);
  });
  it("con letras se sigue buscando por palabras", () => {
    expect(buscar("ana 4567")).toEqual(mismo);
    expect(buscar("ana 300-123-4567")).toEqual([mismo[2]]);
  });
  it("las listas que no buscan teléfonos siguen igual", () => {
    expect(filtrarFilas(amigos, "300-123-4567", texto)).toEqual([mismo[2]]);
  });
});
