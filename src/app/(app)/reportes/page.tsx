"use client";
import Link from "next/link";
import { Suspense, useEffect, useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import { AlertTriangle, ClipboardList, PlusCircle } from "lucide-react";
import { Vacio } from "@/components/ui/Datos";
import TablaDatos, { AvisoTope, Buscador, type Columna } from "@/components/ui/TablaDatos";
import { crearClienteNavegador } from "@/lib/supabase/cliente";
import { filtrarFilas, TOPE } from "@/lib/tabla";
import type { Zona } from "@/lib/tipos";

type Fila = {
  id: string; fecha_jornada: string; responsable_nombre: string; hogares_visitados: number | null; personas_contactadas: number | null;
  manzanas_pendientes: boolean; zonas: { nombre: string } | null;
};

const suma = (de: (f: Fila) => number | null) => (filas: Fila[]) => filas.reduce((a, f) => a + (de(f) ?? 0), 0);
const COLUMNAS: Columna<Fila>[] = [
  { titulo: "Fecha", celda: (f) => <Link className="enlace-celda" href={`/reportes/${f.id}`} style={{ whiteSpace: "nowrap" }}>{f.fecha_jornada}</Link>, orden: (f) => f.fecha_jornada },
  { titulo: "Zona", celda: (f) => <span className="zona-etiqueta">{f.zonas?.nombre ?? "Sin zona"}</span>, orden: (f) => f.zonas?.nombre ?? null },
  { titulo: "Responsable", celda: (f) => f.responsable_nombre, orden: (f) => f.responsable_nombre },
  { titulo: "Hogares", numero: true, celda: (f) => f.hogares_visitados, orden: (f) => f.hogares_visitados, total: suma((f) => f.hogares_visitados) },
  { titulo: "Personas", numero: true, celda: (f) => f.personas_contactadas, orden: (f) => f.personas_contactadas, total: suma((f) => f.personas_contactadas) },
  { titulo: "Mapa", celda: (f) => <span className={`badge ${f.manzanas_pendientes ? "badge-aviso" : "badge-exito"}`}>{f.manzanas_pendientes ? "Falta marcar manzanas" : "Completo"}</span>, orden: (f) => (f.manzanas_pendientes ? 0 : 1) },
];

export default function PaginaReportes() {
  return <Suspense fallback={<p className="tenue">Cargando reportes...</p>}><ListaReportes /></Suspense>;
}

function ListaReportes() {
  const parametros = useSearchParams();
  const [zonas, setZonas] = useState<Zona[]>([]);
  const [zona, setZona] = useState("");
  const [desde, setDesde] = useState("");
  const [hasta, setHasta] = useState("");
  const [pendientes, setPendientes] = useState(parametros.get("pendientes") === "1");
  const [busqueda, setBusqueda] = useState("");
  const [filas, setFilas] = useState<Fila[] | null>(null);
  const [error, setError] = useState(false);

  useEffect(() => {
    void crearClienteNavegador().from("zonas").select("*").order("numero").then(({ data }) => setZonas((data ?? []) as Zona[]));
  }, []);

  useEffect(() => {
    let vigente = true;
    let c = crearClienteNavegador().from("reportes")
      .select("id,fecha_jornada,responsable_nombre,hogares_visitados,personas_contactadas,manzanas_pendientes,zonas(nombre)")
      .order("fecha_jornada", { ascending: false }).order("creado_en", { ascending: false }).limit(TOPE);
    if (zona) c = c.eq("zona_id", zona);
    if (desde) c = c.gte("fecha_jornada", desde);
    if (hasta) c = c.lte("fecha_jornada", hasta);
    if (pendientes) c = c.eq("manzanas_pendientes", true);
    void c.then(({ data, error: fallo }) => {
      if (!vigente) return;
      setError(!!fallo);
      setFilas((data ?? []) as unknown as Fila[]);
    });
    return () => { vigente = false; };
  }, [zona, desde, hasta, pendientes]);

  const visibles = useMemo(() => filtrarFilas(filas ?? [], busqueda, (f) => `${f.responsable_nombre} ${f.zonas?.nombre ?? ""}`), [filas, busqueda]);
  const conFiltros = !!(zona || desde || hasta || pendientes || busqueda);
  const limpiar = () => { setZona(""); setDesde(""); setHasta(""); setPendientes(false); setBusqueda(""); };

  return (
    <div className="pila">
      <div className="cabecera">
        <div>
          <h1><ClipboardList size={28} /><span>Reportes de evangelismo</span></h1>
          <p className="tenue">Las jornadas registradas en cada zona</p>
        </div>
        <Link href="/nuevo-reporte" className="boton"><PlusCircle size={18} /><span>Registrar jornada</span></Link>
      </div>

      <div className="filtros">
        <Buscador valor={busqueda} alCambiar={setBusqueda} ayuda="Buscar por responsable" />
        <label className="campo"><span>Zona</span>
          <select value={zona} onChange={(e) => setZona(e.target.value)}>
            <option value="">Todas mis zonas</option>
            {zonas.map((z) => <option key={z.id} value={z.id}>{z.nombre}</option>)}
          </select>
        </label>
        <label className="campo"><span>Desde</span><input type="date" value={desde} onChange={(e) => setDesde(e.target.value)} /></label>
        <label className="campo"><span>Hasta</span><input type="date" value={hasta} onChange={(e) => setHasta(e.target.value)} /></label>
        <label className={`casilla ${pendientes ? "casilla-activa" : ""}`}>
          <input type="checkbox" checked={pendientes} onChange={(e) => setPendientes(e.target.checked)} /><span>Solo por marcar en el mapa</span>
        </label>
        {conFiltros && <button type="button" className="boton fantasma" onClick={limpiar}>Quitar filtros</button>}
      </div>

      {error && <p className="aviso" role="alert"><AlertTriangle size={18} /><span>No se pudieron cargar los reportes. Recargue la página.</span></p>}
      {(filas?.length ?? 0) >= TOPE && <AvisoTope que="reportes" />}

      {filas === null ? <p className="tenue">Cargando reportes...</p>
        : <TablaDatos nombre="Reportes de evangelismo" columnas={COLUMNAS} filas={visibles} inicial={{ titulo: "Fecha", descendente: true }}
            reinicio={[busqueda, zona, desde, hasta, pendientes].join("|")}
            vacio={!error && <Vacio icono={<ClipboardList size={26} />}
              titulo={conFiltros ? "Ningún reporte coincide con los filtros" : "Todavía no hay reportes"}
              texto={conFiltros ? "Quite algún filtro." : "Registre la primera jornada con el botón de arriba."} />} />}
    </div>
  );
}
