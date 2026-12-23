import { createClient } from "@supabase/supabase-js";
import { describe, expect, it } from "vitest";
import { cargaFallida, falloAlGuardar } from "./territorio";

describe("fallo al guardar", () => {
  const deSiempre = "No se pudo guardar. Revise su conexión e intente de nuevo; lo escrito no se ha perdido.";

  it("un registro nuevo que salió con internet y se quedó sin respuesta pudo quedar guardado", () => {
    expect(falloAlGuardar(0, { nuevo: true, enLinea: true }))
      .toBe("No llegó respuesta y puede que sí se haya guardado. Revise la lista en otra pestaña antes de repetir; lo escrito sigue aquí.");
  });
  it("sin internet, con una respuesta del servidor o al corregir se dice lo de siempre", () => {
    expect(falloAlGuardar(0, { nuevo: true, enLinea: false })).toBe(deSiempre);
    expect(falloAlGuardar(500, { nuevo: true, enLinea: true })).toBe(deSiempre);
    expect(falloAlGuardar(0, { nuevo: false, enLinea: true })).toBe(deSiempre);
  });
  it("las visitas conservan su propio texto en los demás casos", () => {
    const visita = "No se pudo registrar la visita.";
    expect(falloAlGuardar(500, { nuevo: true, enLinea: true }, visita)).toBe(visita);
    expect(falloAlGuardar(0, { nuevo: true, enLinea: true }, visita)).toContain("puede que sí se haya guardado");
  });
  it("la librería da status 0 cuando la respuesta no llega, y otro cuando el servidor contesta", async () => {
    const cliente = (fetch: typeof globalThis.fetch) => createClient("http://x.co", "clave", { global: { fetch }, auth: { persistSession: false, autoRefreshToken: false } });
    const cortada = await cliente(() => Promise.reject(new TypeError("Failed to fetch"))).rpc("guardar_culto");
    const rechazada = await cliente(async () => new Response(JSON.stringify({ message: "no" }), { status: 500 })).rpc("guardar_culto");
    expect([cortada.status, rechazada.status]).toEqual([0, 500]);
  });
});

describe("carga de una ficha", () => {
  const bien = { error: null };
  it("falla si falla cualquiera de sus partes", () => {
    expect(cargaFallida(bien, bien, bien)).toBe(false);
    expect(cargaFallida(bien, { error: { code: "" } }, bien)).toBe(true);
  });
  it("un enlace cortado, con un id que no es válido, es una ficha que no existe y no un fallo de conexión", () => {
    expect(cargaFallida({ error: { code: "22P02" } }, bien)).toBe(false);
  });
});
