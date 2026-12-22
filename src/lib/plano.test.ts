import { describe, expect, it } from "vitest";
import { planoNocturno } from "./plano";

const figuras = (d: string) => d.split("M").length - 1;

describe("planoNocturno", () => {
  it("dibuja siempre el mismo barrio: 88 manzanas y 125 de 880 casas encendidas", () => {
    const p = planoNocturno();
    expect([figuras(p.manzanas), figuras(p.apagadas), figuras(p.encendidas)]).toEqual([88, 755, 125]);
    expect(planoNocturno()).toEqual(p);
  });
});
