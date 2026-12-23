import { describe, expect, it } from "vitest";
import { avisoCasa, duenoAlElegir } from "./casa";

describe("casa reciente", () => {
  const casa = { direccion: "Calle 18B # 19-30" };
  it("avisa cuando la dirección ya no es la de la casa del punto", () => {
    expect(avisoCasa(casa, "Calle 20 # 1-1")).toBe("El punto es de Calle 18B # 19-30. Verifique que sea la casa.");
  });
  it("sin casa elegida, o con la misma dirección escrita de otra forma, no avisa", () => {
    expect(avisoCasa(null, "Calle 20")).toBe("");
    expect(avisoCasa(casa, "  calle 18b  # 19-30 ")).toBe("");
  });
  it("una casa sin dueño no borra el escrito, pero sí el que puso otra casa", () => {
    expect(duenoAlElegir("Hna. Ana", "Hna. Rosa", "")).toBe("Hna. Ana");
    expect(duenoAlElegir("", "Hno. Luis", "Hna. Rosa")).toBe("Hno. Luis");
    expect(duenoAlElegir("", "Hna. Rosa", "Hna. Rosa")).toBe("");
  });
});
