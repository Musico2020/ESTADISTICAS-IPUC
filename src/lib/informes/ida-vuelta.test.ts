// Ida y vuelta con las librerías de verdad (exceljs, papaparse, jspdf): avisa si una
// actualización cambia cómo se escriben o se leen los archivos.
import { afterEach, describe, expect, it, vi } from "vitest";
import ExcelJS from "exceljs";
import Papa from "papaparse";
import { jsPDF } from "jspdf";
import type { DatosInforme } from "./datos";
import { generarExcel } from "./excel";
import { generarPdf } from "./pdf";

const actividad = {
  cultos: { total: 1, hermanos: 8, amigos: 3, ninos: 2, ofrenda: 52500, con_enfermos: 1, se_oro: 1, miercoles: 1, viernes: 0 },
  personas: { vis: 0, amigos: 0, enfermos: 0, piden_oracion: 0, entregaron: 0, congregados: 0 },
  visitas: 0,
  por_zona: [{ numero: 1, nombre: "Zona 1", cultos: 1, hermanos: 8, amigos: 3, ofrenda: 52500, vis: 0, fichas_amigos: 0, entregaron: 0, oracion: 0, visitas: 0 }],
  por_mes: [],
};

const datos: DatosInforme = {
  estadisticas: {
    totales: { jornadas: 1, hogares: 12, personas: 30, visitas: 4, ninos: 0, receptividad: 4.5, pendientes_marcar: 0 },
    por_zona: [{ numero: 1, nombre: "Zona 1", manzanas_total: 40, manzanas_alcanzadas: 10, jornadas: 1, personas: 30 }],
    por_mes: [{ mes: "2026-03", jornadas: 1, personas: 30, hogares: 12 }],
    dificultades: [],
    casos: [],
  },
  reportes: [],
  actividad,
  cultos: [{
    fecha: "2026-03-04", dia_semana: 3, zonas: { nombre: "Zona 1" }, dueno_casa: "María Peña", direccion: "Calle 7 # 3-21, «la esquina»",
    hermanos: 8, amigos: 3, ninos: 2, ofrenda: 52500, hubo_enfermos: true, se_oro_enfermos: true, observaciones: null,
  }],
  desde: "2026-03-01",
  hasta: "2026-03-31",
  zonaNombre: "Todas",
};

// Las mismas llamadas de leerArchivo en administracion/importar/page.tsx.
async function leerLibro(contenido: ArrayBuffer, nombreHoja?: string) {
  const libro = new ExcelJS.Workbook();
  await libro.xlsx.load(contenido);
  const hoja = nombreHoja ? libro.getWorksheet(nombreHoja)! : libro.worksheets[0];
  const encabezados: string[] = [];
  hoja.getRow(1).eachCell((c, n) => {
    encabezados[n] = c.text;
  });
  const filas: Record<string, unknown>[] = [];
  hoja.eachRow((fila, n) => {
    if (n === 1) return;
    const f: Record<string, unknown> = {};
    encabezados.forEach((h, i) => {
      if (!h) return;
      const celda = fila.getCell(i);
      f[h] = celda.value instanceof Date ? celda.value : celda.text;
    });
    filas.push(f);
  });
  return filas;
}

afterEach(() => {
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

describe("Excel", () => {
  it("lo que exporta la aplicación se vuelve a leer igual", async () => {
    let archivo: Blob | undefined;
    const enlace = { href: "", download: "", click: vi.fn() };
    vi.stubGlobal("document", { createElement: () => enlace });
    vi.spyOn(URL, "createObjectURL").mockImplementation((b) => {
      archivo = b as Blob;
      return "blob:prueba";
    });
    vi.spyOn(URL, "revokeObjectURL").mockImplementation(() => {});

    await generarExcel(datos);

    expect(enlace.click).toHaveBeenCalledOnce();
    expect(enlace.download).toBe("informe-evangelismo-2026-03-01-a-2026-03-31.xlsx");
    const [culto] = await leerLibro(await archivo!.arrayBuffer(), "Cultos");
    expect(culto).toEqual({
      Fecha: "2026-03-04", "Día": "Miércoles", Zona: "Zona 1", "Dueño": "María Peña", "Dirección": "Calle 7 # 3-21, «la esquina»",
      Hermanos: "8", Amigos: "3", "Niños": "2", Ofrenda: "52500", "Hubo enfermos": "Sí", "Se oró": "Sí", Observaciones: "",
    });
  });

  it("una fecha de Google Forms llega como fecha y una celda vacía como texto vacío", async () => {
    const libro = new ExcelJS.Workbook();
    const hoja = libro.addWorksheet("Respuestas");
    hoja.addRow(["Fecha de la jornada", "Dirección", "Ofrenda", "Sugerencias"]);
    hoja.addRow([new Date(Date.UTC(2026, 2, 4)), "Niño Jesús n.º 5", 1234.5, null]);

    const [fila] = await leerLibro((await libro.xlsx.writeBuffer()) as ArrayBuffer);

    expect(fila["Fecha de la jornada"]).toEqual(new Date(Date.UTC(2026, 2, 4)));
    expect(fila).toMatchObject({ "Dirección": "Niño Jesús n.º 5", Ofrenda: "1234.5", Sugerencias: "" });
  });
});

describe("CSV", () => {
  it("lee acentos, comillas, comas, saltos de línea, fechas, montos y celdas vacías", () => {
    const csv = 'Fecha,Dirección,Ofrenda,Sugerencias\r\n4/03/2026,"Calle 7, «la ""esquina""»",52500,\r\n\r\n5/03/2026,"Niño Jesús\nsegundo piso",,Ninguna\r\n';
    const r = Papa.parse<Record<string, unknown>>(csv, { header: true, skipEmptyLines: true });

    expect(r.errors).toEqual([]);
    expect(r.data).toEqual([
      { Fecha: "4/03/2026", "Dirección": 'Calle 7, «la "esquina"»', Ofrenda: "52500", Sugerencias: "" },
      { Fecha: "5/03/2026", "Dirección": "Niño Jesús\nsegundo piso", Ofrenda: "", Sugerencias: "Ninguna" },
    ]);
  });
});

describe("PDF", () => {
  it("el informe sale con contenido", async () => {
    let salida: ArrayBuffer | undefined;
    // save descargaría el archivo: aquí solo se guardan sus bytes.
    const api = jsPDF.API as unknown as { save?: (this: jsPDF) => void };
    const anterior = api.save;
    api.save = function () {
      salida = this.output("arraybuffer");
    };
    vi.stubGlobal("fetch", async () => ({ ok: false }));
    try {
      await generarPdf(datos);
    } finally {
      if (anterior) api.save = anterior;
      else delete api.save;
    }
    expect(salida!.byteLength).toBeGreaterThan(1000);
    expect(new TextDecoder().decode(salida!.slice(0, 5))).toBe("%PDF-");
  });
});
