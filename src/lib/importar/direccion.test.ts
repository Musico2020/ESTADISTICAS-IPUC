import { describe, expect, it } from "vitest";
import * as turf from "@turf/turf";
import { claveVia, leerDirecciones, normalizarDireccion, ubicarDirecciones, type ManzanaGeo, type Via } from "./direccion";

// Cuadrícula de prueba: calles horizontales y carreras verticales separadas unos 110 m.
const P = 0.001;
const via = (nombre: string, desde: [number, number], hasta: [number, number]): Via => ({ nombre, linea: turf.lineString([desde, hasta]) });
const vias: Via[] = [
  via("Calle 10", [-0.002, 0], [0.004, 0]),
  via("Calle 11", [-0.002, P], [0.004, P]),
  via("Carrera 20", [0, -0.002], [0, 0.004]),
  via("Carrera 21", [P, -0.002], [P, 0.004]),
  via("Carrera 22", [2 * P, -0.002], [2 * P, 0.004]),
];
// Manzanas con un margen de 8 m respecto a las vías.
const m = 0.00008;
const cuadra = (id: string, zona: string, x: number, y: number): ManzanaGeo => ({
  id, zona_id: zona, geometria: turf.bboxPolygon([x + m, y + m, x + P - m, y + P - m]).geometry,
});
const manzanas = [cuadra("A", "z1", 0, 0), cuadra("B", "z1", P, 0), cuadra("C", "z2", 0, -P)];

describe("normalizarDireccion", () => {
  it("escribe completos los tipos de vía y une la letra al número", () => {
    expect(normalizarDireccion("Kra 21 # 16 - 51")).toBe("carrera 21 # 16 - 51");
    expect(normalizarDireccion("Diag 19 A#21-45")).toBe("diagonal 19a # 21-45");
    expect(normalizarDireccion("Celle 16a y Transv 22")).toBe("calle 16a ; transversal 22");
    expect(normalizarDireccion("𝒄𝒓𝒂 20 𝒄𝒐𝒏 19")).toBe("carrera 20 con 19");
  });
  it("las claves de vía ignoran mayúsculas y el espacio antes de Bis", () => {
    expect(claveVia("Calle 18 Bis")).toBe("calle 18bis");
    expect(claveVia("Carrera 18a")).toBe(claveVia("Carrera 18A"));
  });
});

describe("leerDirecciones", () => {
  it("lee placas, cruces y placas que repiten la vía anterior", () => {
    expect(leerDirecciones("Calle 17a#21-59, #21-41")).toEqual([
      { tipo: "calle", numero: "17a", cruce: "21", metros: 59 },
      { tipo: "calle", numero: "17a", cruce: "21", metros: 41 },
    ]);
    expect(leerDirecciones("Tranv 18c con 20")).toEqual([{ tipo: "transversal", numero: "18c", cruce: "20", metros: null }]);
    expect(leerDirecciones("Karrera 21 Calle 16")).toEqual([{ tipo: "carrera", numero: "21", cruce: "16", metros: null }]);
    expect(leerDirecciones("Calle18a19c")).toEqual([{ tipo: "calle", numero: "18a", cruce: "19c", metros: null }]);
    expect(leerDirecciones("17A#21-28")).toEqual([{ tipo: "calle", numero: "17a", cruce: "21", metros: 28 }]);
  });
  it("no inventa direcciones donde no las hay", () => {
    expect(leerDirecciones("Una")).toEqual([]);
    expect(leerDirecciones("Casa del hermano Lázaro")).toEqual([]);
    expect(leerDirecciones("Diagonal 16 e se evangelizó en 5 hogares")).toEqual([]);
  });
});

describe("ubicarDirecciones", () => {
  it("avanza los metros de la placa desde el cruce y toma la manzana de esa cuadra", () => {
    // Calle 10 # 21-50: sobre la Calle 10, 50 m después de la Carrera 21 hacia la 22: manzana B.
    expect(ubicarDirecciones("Calle 10 # 21-50", vias, manzanas).manzanas).toEqual(["B"]);
    // Calle 10 # 20-50: entre las carreras 20 y 21: manzana A (o C, al otro lado de la calle).
    expect(["A", "C"]).toContain(ubicarDirecciones("Calle 10 # 20-50", vias, manzanas).manzanas[0]);
  });
  it("prefiere las manzanas de las zonas indicadas", () => {
    expect(ubicarDirecciones("Calle 10 # 20-50", vias, manzanas, new Set(["z2"])).manzanas).toEqual(["C"]);
    expect(ubicarDirecciones("Calle 10 # 20-50", vias, manzanas, new Set(["z1"])).manzanas).toEqual(["A"]);
  });
  it("ubica cruces y no devuelve nada si la vía no existe", () => {
    expect(ubicarDirecciones("Carrera 21 con 11", vias, manzanas).manzanas).toHaveLength(1);
    expect(ubicarDirecciones("Calle 99 # 20-10", vias, manzanas).manzanas).toEqual([]);
  });
});

describe("puntoDeDireccion", () => {
  it("devuelve un punto dentro de la manzana de la dirección", async () => {
    const { puntoDeDireccion } = await import("./direccion");
    const r = puntoDeDireccion("Calle 10 # 21-50", vias, manzanas);
    expect(r).not.toBeNull();
    expect(turf.booleanPointInPolygon([r!.lon, r!.lat], manzanas[1].geometria)).toBe(true);
    expect(r!.leida).toBe("calle 10 # 21-50");
    expect(puntoDeDireccion("Una", vias, manzanas)).toBeNull();
  });
});
