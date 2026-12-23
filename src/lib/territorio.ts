"use client";
import { useEffect, useState } from "react";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import type { Sector, Zona } from "@/lib/tipos";

/** Zonas y sectores para los formularios. Se cargan una vez. */
export function useTerritorio() {
  const [t, setT] = useState<{ zonas: Zona[]; sectores: Sector[]; fallo: boolean }>({ zonas: [], sectores: [], fallo: false });
  useEffect(() => {
    const db = crearClienteNavegador();
    void Promise.all([db.from("zonas").select("*").order("numero"), db.from("sectores").select("*").order("numero")]).then(([z, s]) =>
      setT({ zonas: (z.data ?? []) as Zona[], sectores: (s.data ?? []) as Sector[], fallo: !!(z.error || s.error) }));
  }, []);
  return t;
}
export const FALLO_ZONAS = "No se pudieron cargar las zonas. Revise su conexión y recargue la página.";
const FALLO_GUARDAR = "No se pudo guardar. Revise su conexión e intente de nuevo; lo escrito no se ha perdido.";
const SIN_RESPUESTA = "No llegó respuesta y puede que sí se haya guardado. Revise la lista en otra pestaña antes de repetir; lo escrito sigue aquí.";

/**
 * Lo que se dice cuando no se pudo guardar. Con status 0 la respuesta nunca llegó: un registro nuevo que salió con
 * internet pudo quedar guardado, y repetirlo lo duplicaría. [enLinea] es lo que decía el navegador al enviarlo, porque
 * la red se puede caer cuando el registro ya salió. [otro] es el texto de los demás casos.
 */
export const falloAlGuardar = (status: number, { nuevo, enLinea }: { nuevo: boolean; enLinea: boolean }, otro = FALLO_GUARDAR) =>
  (status === 0 && nuevo && enLinea ? SIN_RESPUESTA : otro);

/**
 * Espera un guardado 45 segundos como mucho: si la señal se va sin cerrar la conexión, el navegador puede esperar minutos
 * con el formulario quieto. Después queda como cualquier respuesta que no llegó, con status 0.
 * No basta con darle [corte] a la librería: antes de enviar renueva la sesión vencida, y esa espera no lo mira. Con [corte]
 * el registro tampoco sale tarde. AbortSignal.timeout haría algo parecido, pero los iPhone viejos no lo tienen.
 */
export const conLimite = <R extends { status: number }>(guardar: (corte: AbortSignal) => PromiseLike<R>) => new Promise<R>((listo, mal) => {
  const control = new AbortController();
  const cortar = () => {
    control.abort();
    listo({ data: null, error: { message: "Sin respuesta", code: "" }, status: 0 } as unknown as R);
  };
  // En dos pasos: si la página estuvo detenida (la pregunta de salir abierta), así se lee antes la respuesta que ya había llegado.
  setTimeout(() => setTimeout(cortar, 1_000), 44_000);
  guardar(control.signal).then(listo, mal);
});

/** Si falló la carga de una ficha o de una de sus partes. Un id mal copiado (22P02) no es un fallo: esa ficha no existe. */
export const cargaFallida = (...respuestas: { error: { code: string } | null }[]) => respuestas.some((r) => r.error && r.error.code !== "22P02");
