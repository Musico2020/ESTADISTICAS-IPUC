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
export const FALLO_GUARDAR = "No se pudo guardar. Revise su conexión e intente de nuevo; lo escrito no se ha perdido.";
