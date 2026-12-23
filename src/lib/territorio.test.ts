import { createClient } from "@supabase/supabase-js";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { cargaFallida, conLimite, falloAlGuardar } from "./territorio";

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

describe("límite de un guardado", () => {
  beforeEach(() => {
    vi.useFakeTimers();
    // No existe en los iPhone viejos: usarla impediría guardar.
    vi.spyOn(AbortSignal, "timeout").mockImplementation(() => { throw new TypeError("AbortSignal.timeout is not a function"); });
  });
  afterEach(() => { vi.useRealTimers(); vi.restoreAllMocks(); });

  /** Guarda contra un servidor que recibe y nunca contesta: solo el corte termina la espera, como en el navegador. */
  function guardarSinRespuesta(sesion: () => Promise<string>) {
    const enviado = vi.fn((_: unknown, opciones?: RequestInit) => new Promise<Response>((_ok, mal) => {
      const corte = opciones!.signal!;
      if (corte.aborted) mal(corte.reason);
      corte.addEventListener("abort", () => mal(corte.reason));
    }));
    const cliente = createClient("http://x.co", "clave", { global: { fetch: enviado as typeof fetch }, accessToken: sesion });
    const visto: { r?: { data: unknown; error: unknown; status: number } } = {};
    void conLimite((corte) => cliente.rpc("guardar_culto").abortSignal(corte)).then((r) => { visto.r = r; });
    return { visto, cortes: () => enviado.mock.calls.map(([, opciones]) => opciones!.signal!.aborted) };
  }

  it("a los 45 segundos deja de esperar y queda como una respuesta que no llegó", async () => {
    const { visto, cortes } = guardarSinRespuesta(async () => "sesion");
    await vi.advanceTimersByTimeAsync(44_999);
    expect(visto.r).toBeUndefined();
    expect(cortes()).toEqual([false]);
    await vi.advanceTimersByTimeAsync(1);
    expect(visto.r).toMatchObject({ data: null, error: { code: "" }, status: 0 });
    expect(cortes()).toEqual([true]);
  });
  it("también si la librería sigue renovando la sesión, y el registro ya no sale después", async () => {
    const { visto, cortes } = guardarSinRespuesta(() => new Promise((ok) => setTimeout(() => ok("sesion"), 60_000)));
    await vi.advanceTimersByTimeAsync(45_000);
    expect(visto.r?.status).toBe(0);
    expect(cortes()).toEqual([]);
    await vi.advanceTimersByTimeAsync(15_000);
    // Con la señal ya cortada, fetch no envía nada.
    expect(cortes()).toEqual([true]);
  });
  it("si contestan a tiempo, da esa respuesta", async () => {
    const respuesta = { data: "id", error: null, status: 200 };
    const r = conLimite(() => new Promise<typeof respuesta>((ok) => setTimeout(() => ok(respuesta), 44_000)));
    await vi.advanceTimersByTimeAsync(44_000);
    expect(await r).toBe(respuesta);
  });
  it("si el reloj venció con la página detenida, gana la respuesta que ya había llegado", async () => {
    // Con «¿Salir sin guardar?» abierta la página no corre: al cerrarla, el reloj vencido pasa antes que la respuesta.
    const respuesta = { data: "id", error: null, status: 200 };
    let leer = () => {};
    const r = conLimite(() => new Promise<typeof respuesta>((ok) => { leer = () => ok(respuesta); }));
    vi.advanceTimersToNextTimer();
    leer();
    expect(await r).toBe(respuesta);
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
