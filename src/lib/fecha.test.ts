import { describe, expect, it } from "vitest";
import { fechaColombia, hoyColombia, limitesColombia, textoFecha } from "./fecha";

describe("fechas", () => {
  it("de noche en Colombia sigue siendo el mismo día aunque en UTC ya sea mañana", () => {
    expect(hoyColombia(new Date("2026-12-23T01:30:00Z"))).toBe("2026-12-22");
    expect(hoyColombia(new Date("2026-12-23T05:00:00Z"))).toBe("2026-12-23");
  });
  it("escribe la fecha en palabras y dice si es hoy", () => {
    expect(textoFecha("2026-12-22", "2026-12-22")).toBe("Hoy, martes 22 de diciembre");
    expect(textoFecha("2026-12-16", "2026-12-22")).toBe("Miércoles 16 de diciembre");
    expect(textoFecha("2025-12-31", "2026-12-22")).toBe("Miércoles 31 de diciembre de 2025");
    expect(textoFecha("", "2026-12-22")).toBe("Sin fecha");
  });
  it("un registro de las 8 de la noche es de ese día, no del siguiente", () => {
    expect(fechaColombia("2026-12-23T01:00:00.123456+00:00")).toBe("2026-12-22");
    expect(fechaColombia("2026-12-23T05:00:00+00:00")).toBe("2026-12-23");
  });
  it("un período va del comienzo del primer día al final del último, en Colombia", () => {
    const [inicio, fin] = limitesColombia("2026-12-01", "2026-12-22");
    const dentro = (iso: string) => Date.parse(inicio) <= Date.parse(iso) && Date.parse(iso) <= Date.parse(fin);
    expect(dentro("2026-12-23T01:00:00Z")).toBe(true); // 22 de diciembre, 8:00 p. m.
    expect(dentro("2026-12-01T05:00:00Z")).toBe(true); // 1 de diciembre, 12:00 a. m.
    expect(dentro("2026-12-01T04:59:59.999Z")).toBe(false); // 30 de noviembre, 11:59 p. m.
    expect(dentro("2026-12-23T04:59:59.999Z")).toBe(true); // 22 de diciembre, 11:59 p. m.
    expect(dentro("2026-12-23T05:00:00Z")).toBe(false); // 23 de diciembre, 12:00 a. m.
  });
});
