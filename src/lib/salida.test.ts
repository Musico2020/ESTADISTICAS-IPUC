import { describe, expect, it } from "vitest";
import { hayCambios, saleDeAqui } from "./salida";

describe("salir sin guardar", () => {
  const base = { direccion: "", manzanas: ["a", "b"], integrantes: [{ nombre: "" }], lat: null as number | null };

  it("sin tocar nada no hay cambios", () => expect(hayCambios(base, { ...base })).toBe(false));
  it("un texto, un punto o un integrante nuevo son cambios", () => {
    expect(hayCambios(base, { ...base, direccion: "Calle 1" })).toBe(true);
    expect(hayCambios(base, { ...base, lat: 10.4 })).toBe(true);
    expect(hayCambios(base, { ...base, integrantes: [...base.integrantes, { nombre: "" }] })).toBe(true);
  });
  it("cambiar y deshacer es igual que no cambiar, también al volver a marcar una manzana", () => {
    expect(hayCambios(base, { ...base, direccion: "", manzanas: ["b", "a"] })).toBe(false);
    expect(hayCambios(base, { ...base, manzanas: ["b"] })).toBe(true);
  });
  it("comparar no cambia el orden de la lista", () => {
    const d = { ...base, manzanas: ["b", "a"] };
    hayCambios(base, d);
    expect(d.manzanas).toEqual(["b", "a"]);
  });

  const aqui = "http://x.co/cultos/1";
  it("sale: otra ruta u otra consulta del mismo sitio", () => {
    expect(saleDeAqui("http://x.co/cultos", aqui)).toBe(true);
    expect(saleDeAqui("http://x.co/cultos/1?ver=2", aqui)).toBe(true);
  });
  it("no se pregunta: la misma página, un ancla, o un sitio de fuera (lo pregunta el navegador)", () => {
    expect(saleDeAqui(aqui, aqui)).toBe(false);
    expect(saleDeAqui(aqui + "#", aqui)).toBe(false);
    expect(saleDeAqui("http://otro.co/", aqui)).toBe(false);
    expect(saleDeAqui("mailto:a@b.co", aqui)).toBe(false);
  });
});
