import { describe, expect, it } from "vitest";
import { hoyColombia, textoFecha } from "./fecha";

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
});
